adsHandTools = adsHandTools or {}

local M = adsHandTools

-- The held tool owns its hover hint. Only action results and changes of state
-- send a timed card, with a separate tone for interrupted work.
-- Reload markers describe the aimed oil container or a single cartridge.
-- Box stock and grease discarded from the gun are separate from the new charge.
-- The supply card reads the active tool's native units, including streamed gun levels.

-- ==========================================================
--                         CONSTANTS
-- ==========================================================

local MOD_NAME = g_currentModName
local SPEC_NAME = "spec_" .. MOD_NAME .. ".adsHandTools"
local LEGACY_GREASE_GUN_FILENAME = string.lower(g_currentModDirectory .. "objects/greaseGun/greaseGun.xml"):gsub("\\", "/")
local LEGACY_AIR_BLOWER_FILENAME = string.lower(g_currentModDirectory .. "objects/airBlower/airBlower.xml"):gsub("\\", "/")
local JUMPER_CABLES_ITEM_FILENAME = g_currentModDirectory .. "objects/jumperCables/jumperCablesItem.xml"
local LEGACY_JUMPER_CABLES_FILENAME = string.lower(g_currentModDirectory .. "objects/jumperCables/jumperCables.xml"):gsub("\\", "/")

-- The air blower uses the remote carrier's requested target on the server.
-- Radiator dust uses the raycast distance or stays at the nozzle. Loose
-- filters use smaller fan dust puffs at the contact point, or at the part
-- on a listen server. Only the server removes their releasable clogging.
-- Call the part's registered methods: its vehicle specialization class may
-- live in a different script environment from this hand-tool specialization.
-- The compressor's native tether handles holder transfer. Each client draws
-- the deployed hose from the same holder and gun nodes. The Daily and
-- SU-400 use the reel tangent. Dedicated hosts skip hose and dust visuals.
-- Server trigger edges and receiver run-on drive AC-100 energy metering.

-- The physical grease gun proxy connects once per held-use session and
-- animates the lever/body for server-confirmed strokes. The local pose/queue is
-- visual only; it does not affect grease use or saved/networked state.
-- Successful strokes confirm each serviced point through the maintenance
-- history, so workshop recommendations follow the achieved lubrication.
-- The connection phase blends into a forward, tilted working grip retained
-- between strokes, then releases it smoothly on disconnect.
-- The owner's timed reload withdraws the follower, opens the barrel and
-- inserts a matching cartridge; only the finished server request moves grease.
-- The lever oiler shares the held-use and refill protocol, including the
-- stroke counter. Its reservoir and the loose bottle both use ml. Only the
-- oiler can service an implement chain, and only the gun accepts cartridges.
-- The server checks the chain drive at connection and before every dose.
-- The paid cost follows the oil into the reservoir and then into the log.
-- Both oil items require access at aim, on press and at server commit.
-- Either oil item can be held. The same owner animation hides the other
-- item in the world while its collider remains available for aim checks.
-- Nearby cartridges and the aimed reload use world points in ADS_ServicePointHud.

-- The loose handheld leads share one static mesh until the first clamp
-- pair connects. Each client then draws two adaptive ropes. A free
-- end follows its clamp sleeve, a connected end follows the cached underbody
-- anchor shared with the mobile charger. The physical tool's proxy remains
-- with its carrier while both clamps are connected so they can start the
-- recipient in the cab. The connection is transient.
-- Connected mobile-charger clamps leave the player's inventory through a
-- native holder transfer while power remains connected. The parked tool
-- stays unavailable until the player disconnects it from the vehicle.
-- The charger clamps also connect to a loose battery part on the ground
-- (ADS_ConsumablePack); the server then charges it on the cables' timer.
-- Attached jumper and charger leads release when their configured range is exceeded.
-- Initial streams and live events retain unloaded cable endpoints by ID.
-- The latest event replaces both ends, including a disconnect during join.
-- Parked clamps are released two ways: empty hands clicking the connected
-- target put them into the player's hands ("jumperDisconnect"); the charger's
-- holder action (R) at the pocket leaves them stored there ("jumperStore").
-- Both require access to the charger. Taking clamps at the battery also
-- requires access to the target. Owners can always reclaim leads at the unit
-- after permission to work on a customer's vehicle expires.
-- Both play the disconnect sound for every peer near the tool.
-- Vehicle exclusion releases both ends through the same replicated state.
local connectedPowerTools = {}

-- Refresh interval of the bottom hint line; every refresh costs a raycast.
local ACTION_HINT_REFRESH_MS = 200
local stopGreaseUse
local getAirSupplyBlockText

-- Icons of the bottom hint line, relative to the mod directory.
local HINT_ICONS = {
    greaseGun = "images/icons/workshop/workshop_lubrication.dds",
    airBlower = "images/icons/service/components/radiator.dds",
    airFilter = "images/icons/service/consumables/airFilter.dds",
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
local function canUseServiceTools(vehicle, player)
    if ADS_Workshop ~= nil and ADS_Workshop.canUseServiceTools ~= nil then
        return ADS_Workshop.canUseServiceTools(vehicle, player)
    end
    local mission = g_currentMission
    local access = mission ~= nil and mission.accessHandler or nil
    return access == nil or access.canPlayerAccess == nil or access:canPlayerAccess(vehicle, player) ~= false
end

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

    if string.find(configFileName, "chainoilhand", 1, true) then
        return "chainOilBottle"
    end

    if string.find(configFileName, "greasegun", 1, true) or string.find(configFileName, "leveroilerhand", 1, true) then
        return "greaseGun"
    end

    if string.find(configFileName, "jumpercables", 1, true) then
        return "jumperCables"
    end

    return "unknown"
end

-- The shop blow gun (objects/airGun) runs on a machine's own compressed air.
local function getIsVehicleAirGun(handTool)
    local configFileName = string.lower(handTool ~= nil and handTool.configFileName or ""):gsub("\\", "/")
    return string.find(configFileName, "airgun/vehicleairblowerhand", 1, true) ~= nil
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

-- The vehicle's native base color drives the case atlas or the painted mesh
-- slots. Tethered tools are separate objects, so apply their finish after
-- either load order. The holder and vehicle configuration already synchronize.
local TOOL_BOX_FILENAME = string.lower(g_currentModDirectory .. "objects/toolBox/toolBox.xml"):gsub("\\", "/")
-- Saves from the separate set entry still use the same case model.
local TOOL_BOX_SET_FILENAME = string.lower(g_currentModDirectory .. "objects/toolBox/toolBoxSet.xml"):gsub("\\", "/")
local TOOL_BOX_MATERIAL_SLOT = "adsToolBox_mat"
local WRENCH_MATERIAL_SLOT = "adsImpactWrench_mat"
local GREASE_GUN_ITEM_FILENAME = string.lower(g_currentModDirectory .. "objects/greaseGun/greaseGunItem.xml"):gsub("\\", "/")

-- The cart and gun slots are zero-based subsets of their respective body meshes.
local TETHERED_PAINT = {
    [string.lower(g_currentModDirectory .. "objects/airCompressor/airCompressor.xml"):gsub("\\", "/")] = {
        body = "compressorVisual", bodyMaterial = 0, tool = "gunVisual", toolMaterial = 1
    },
    -- The shop blow gun has no holder: only its own housing is tinted, like the compressor's gun.
    [string.lower(g_currentModDirectory .. "objects/airGun/airGunItem.xml"):gsub("\\", "/")] = {
        body = "gunVisual", bodyMaterial = 1
    },
    [string.lower(g_currentModDirectory .. "objects/oilDispenser/oilDispenser.xml"):gsub("\\", "/")] = {
        body = "body", bodyMaterial = 1, tool = "gun_body", toolMaterial = 2,
        extraBodies = {"fdBatteryKit"}
    },
    [string.lower(g_currentModDirectory .. "objects/drumTrolley/drumTrolley.xml"):gsub("\\", "/")] = {
        body = "body", bodyMaterial = 0
    },
    [string.lower(g_currentModDirectory .. "objects/oilDrainCart/oilDrainCart.xml"):gsub("\\", "/")] = {
        body = "cartVisual", bodyMaterial = 2, tool = "gun_body", toolMaterial = 2,
        extraBodies = {"odBatteryKit", "odTankKit"}
    }
}

local LEGACY_PAINT_IDS = {
    [TOOL_BOX_FILENAME] = { ["1"] = "GRAPHITE", ["2"] = "NAVY", ["3"] = "OLIVE" },
    [GREASE_GUN_ITEM_FILENAME] = { ["1"] = "SAFETY_YELLOW", ["2"] = "SIGNAL_RED", ["3"] = "COBALT_BLUE" }
}

local function getEquipmentFilename(vehicle)
    local filename = vehicle ~= nil and vehicle.configFileName or nil
    if type(filename) == "string" then
        return string.lower(filename):gsub("\\", "/")
    end
    return nil
end

local function isToolBox(vehicle)
    local filename = getEquipmentFilename(vehicle)
    return filename == TOOL_BOX_FILENAME or filename == TOOL_BOX_SET_FILENAME
end

local function migrateEquipmentPaint(loadingData, savegame)
    local storeItem = loadingData.storeItem
    local filename = storeItem ~= nil and storeItem.xmlFilename or nil
    local legacyIds = filename ~= nil and LEGACY_PAINT_IDS[string.lower(filename):gsub("\\", "/")] or nil
    if legacyIds == nil or savegame == nil or savegame.xmlFile == nil or loadingData.configurations.baseColor ~= nil then
        return
    end

    -- The stock loader skips the retired design category. Recover its choices
    -- before the vehicle fills in the default base color.
    for _, key in savegame.xmlFile:iterator(savegame.key .. ".configuration") do
        if savegame.xmlFile:getValue(key .. "#name") == "design" then
            local saveId = legacyIds[savegame.xmlFile:getValue(key .. "#id")]
            local configId = saveId ~= nil and ConfigurationUtil.getConfigIdBySaveId(filename, "baseColor", saveId) or nil
            if configId ~= nil then
                local bought = loadingData.boughtConfigurations
                bought.baseColor = bought.baseColor or {}
                bought.baseColor[configId] = true
                if savegame.xmlFile:getValue(key .. "#isActive", true) then
                    loadingData.configurations.baseColor = configId
                end
            end
        end
    end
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
    if configItem.configName ~= "baseColor" or not isToolBox(vehicle) then
        return
    end

    forEachShape(resolveMappedNode(vehicle, "toolBox_vis"), function(node)
        if getName(node):sub(1, 10) == "casePaint_" then
            setMaterialSlotName(node, 0, TOOL_BOX_MATERIAL_SLOT)
        end
    end)
end

local function applyToolBoxWrenchMaterial(vehicle, handTool, configItem)
    local node = handTool ~= nil and resolveMappedNode(handTool, "wrench_vis") or nil
    if node == nil then
        return
    end

    local appliedFromXML = false
    if configItem.configKey ~= "" and vehicle.xmlFile ~= nil then
        vehicle.xmlFile:iterate(configItem.configKey .. ".material", function(_, materialKey)
            if vehicle.xmlFile:getValue(materialKey .. "#materialSlotName") == WRENCH_MATERIAL_SLOT then
                local material = VehicleMaterial.new(vehicle.baseDirectory)
                material:loadFromXML(vehicle.xmlFile, materialKey, vehicle.customEnvironment)
                -- Trigger and socket are child shapes of the body with the same material.
                forEachShape(node, function(shape)
                    material:applyToMaterial(shape, 0)
                end)
                appliedFromXML = true
            end
        end)
    end

    if not appliedFromXML and configItem.getColorAndMaterialFromVehicle ~= nil then
        local color = configItem:getColorAndMaterialFromVehicle(vehicle)
        if color ~= nil then
            forEachShape(node, function(shape)
                setShaderParameter(shape, "colorScale", color[1], color[2], color[3], nil, false, 0)
            end)
        end
    end
end

local function applyEquipmentPaint(object, mapping, materialIndex, color)
    local node = resolveMappedNode(object, mapping)
    if node ~= nil then
        setShaderParameter(node, "colorScale", color[1], color[2], color[3], nil, false, materialIndex)
    end
end

local function applyToolBoxToolPaint(vehicle, tool, configItem)
    applyToolBoxWrenchMaterial(vehicle, tool, configItem)
    local mappings = tool ~= nil and tool.i3dMappings or nil
    if mappings == nil or mappings.accentUpper == nil then return end
    local color = configItem:getColorAndMaterialFromVehicle(vehicle)
    applyEquipmentPaint(tool, "accentUpper", 0, color)
    if mappings.accentLower ~= nil then applyEquipmentPaint(tool, "accentLower", 0, color) end
end

local function updateEquipmentPaint(vehicle, configItem)
    if configItem.configName ~= "baseColor" then
        return
    end

    local filename = getEquipmentFilename(vehicle)
    local paint = TETHERED_PAINT[filename]
    local spec = vehicle.spec_handToolHolders
    local holders = spec ~= nil and spec.handToolHolders or {}
    if paint ~= nil then
        local color = configItem:getColorAndMaterialFromVehicle(vehicle)
        applyEquipmentPaint(vehicle, paint.body, paint.bodyMaterial, color)
        if paint.extraBodies ~= nil then
            for _, mapping in ipairs(paint.extraBodies) do
                applyEquipmentPaint(vehicle, mapping, 0, color)
            end
        end
        for _, holder in ipairs(holders) do
            applyEquipmentPaint(holder.spawnedHandTool, paint.tool, paint.toolMaterial, color)
        end
    elseif filename == TOOL_BOX_FILENAME then
        for _, holder in ipairs(holders) do
            applyToolBoxToolPaint(vehicle, holder.spawnedHandTool, configItem)
        end
    end
end

local function onEquipmentToolLoaded(holder, handTool)
    local vehicle = holder.parent
    local filename = getEquipmentFilename(vehicle)
    local paint = TETHERED_PAINT[filename]
    if handTool == nil or (paint == nil and filename ~= TOOL_BOX_FILENAME) then
        return
    end

    local configId = vehicle.configurations ~= nil and vehicle.configurations.baseColor or 1
    local configItem = ConfigurationUtil.getConfigItemByConfigId(vehicle.configFileName, "baseColor", configId)
    if configItem ~= nil then
        if paint ~= nil then
            applyEquipmentPaint(handTool, paint.tool, paint.toolMaterial, configItem:getColorAndMaterialFromVehicle(vehicle))
        else
            applyToolBoxToolPaint(vehicle, handTool, configItem)
        end
    end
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

local function isConnectedChargerHolder(holder)
    local tool = holder ~= nil and holder:getHandTool() or nil
    local spec = tool ~= nil and tool[SPEC_NAME] or nil
    return spec ~= nil and spec.isMobileChargerCables and spec.connectedVehicleA ~= nil
end

local EQUIPMENT_PICKUP = {
    [MOD_NAME .. ".adsPushableAirCompressor"] = "airGun",
    [MOD_NAME .. ".adsPushableMobileCharger"] = "jumperCables",
    [MOD_NAME .. ".adsPortableCharger"] = "jumperCables",
    [MOD_NAME .. ".adsPushableOilDispenser"] = "oilGun"
}

function M.getEquipmentPickupHolder(vehicle)
    local icon = vehicle ~= nil and EQUIPMENT_PICKUP[vehicle.typeName] or nil
    if icon == nil then return end
    local spec = vehicle.spec_handToolHolders
    local holder = spec ~= nil and spec.handToolHolders ~= nil and spec.handToolHolders[1] or nil
    if holder ~= nil and holder.holderNode ~= nil and holder.holderNode ~= 0 and holder.activatable ~= nil then
        return holder, icon
    end
end

function M.getEquipmentControlTool(holder, player)
    if holder == nil or player == nil or player ~= g_localPlayer then return end
    local vehicle = holder.parent
    if player:getIsInVehicle() or player:getAreHandsHoldingObject()
        or vehicle == nil or vehicle.isDeleted or vehicle.markedForDeletion
        or vehicle.dynamicMountObject ~= nil or vehicle.tensionMountObject ~= nil
        or not holder.isPlayerInRange or isConnectedChargerHolder(holder) then return end
    local held = player:getHeldHandTool()
    if held ~= nil then
        local tether = held.spec_tethered
        if not held.isDeleted and tether ~= nil and tether.attachedHolder == holder
            and holder:getCanPickupHandTool(held) then
            return held, true
        end
        return
    end
    local tool = holder:getHandTool()
    if tool ~= nil and not tool.isDeleted and player:getCanPickupHandTool(tool) then
        return tool, false
    end
end

function M.activateEquipmentControl(holder, player, expectedTool, returning)
    local tool, isReturn = M.getEquipmentControlTool(holder, player)
    if tool ~= nil and tool == expectedTool and isReturn == returning and holder.activatable:getIsActivatable() then
        holder.activatable:run()
    end
end

function M.installToolBoxColorHooks()
    if VehicleLoadingData ~= nil then
        VehicleLoadingData.setSavegameData = Utils.appendedFunction(VehicleLoadingData.setSavegameData, migrateEquipmentPaint)
    end
    if VehicleConfigurationItemColor ~= nil then
        VehicleConfigurationItemColor.onPostLoad = Utils.prependedFunction(
            VehicleConfigurationItemColor.onPostLoad,
            function(configItem, vehicle)
                prepareToolBoxMaterialSlots(vehicle, configItem)
            end
        )
    end
    VehicleConfigurationDataMaterial.onLoadFinished = Utils.prependedFunction(
        VehicleConfigurationDataMaterial.onLoadFinished, prepareToolBoxMaterialSlots)
    VehicleConfigurationDataMaterial.onLoadFinished = Utils.appendedFunction(
        VehicleConfigurationDataMaterial.onLoadFinished, updateEquipmentPaint)
    HandToolHolder.onSpawnedHandToolLoaded = Utils.appendedFunction(
        HandToolHolder.onSpawnedHandToolLoaded, onEquipmentToolLoaded)
    HandToolHolder.onFinishedLoading = Utils.overwrittenFunction(
        HandToolHolder.onFinishedLoading, onToolBoxHolderFinishedLoading)
    HandToolHolderActivatable.run = Utils.overwrittenFunction(HandToolHolderActivatable.run, function(activatable, superFunc)
        if ADS_ToolCase ~= nil and ADS_ToolCase.blocksHolderAction ~= nil
            and ADS_ToolCase.blocksHolderAction(activatable) then return end
        if ADS_OilDrainCart ~= nil and ADS_OilDrainCart.blocksHolderAction(activatable) then return end
        if isConnectedChargerHolder(activatable.handToolHolder) then
            local tool = activatable.handToolHolder:getHandTool()
            M.requestParkedChargerAction(tool, "jumperStore", tool[SPEC_NAME].connectedVehicleA)
            return
        end
        return superFunc(activatable)
    end)
    if HandToolHolderActivatable.getIsActivatable ~= nil then
        HandToolHolderActivatable.getIsActivatable = Utils.overwrittenFunction(
            HandToolHolderActivatable.getIsActivatable, function(activatable, superFunc)
                -- R cancels the current placement even beside a tool holder.
                if (ADS_DrumPlacement ~= nil and ADS_DrumPlacement.isActive())
                    or (ADS_HeaterDelivery ~= nil and ADS_HeaterDelivery.isActive())
                    or (ADS_WasteOilDelivery ~= nil and ADS_WasteOilDelivery.isActive())
                    or (ADS_InstallationBox ~= nil and ADS_InstallationBox.isActive()) then return false end
                if ADS_ToolCase ~= nil and ADS_ToolCase.blocksHolderAction ~= nil
                    and ADS_ToolCase.blocksHolderAction(activatable) then return false end
                if isConnectedChargerHolder(activatable.handToolHolder) then
                    local holder = activatable.handToolHolder
                    if not holder.isPlayerInRange then return false end
                    local tool = holder:getHandTool()
                    if not M.canStoreMobileCharger(tool, g_localPlayer) then return false end
                    -- the parked leads' "take" becomes "disconnect and store"
                    local target = tool[SPEC_NAME].connectedVehicleA
                    activatable.adsTakeText = activatable.adsTakeText or activatable.activateText
                    activatable.activateText = string.format(g_i18n:getText("ads_hint_jumper_disconnect"),
                        target ~= nil and target.getFullName ~= nil and target:getFullName() or "")
                    return true
                end
                if activatable.adsTakeText ~= nil then
                    activatable.activateText = activatable.adsTakeText
                    activatable.adsTakeText = nil
                end
                if ADS_OilDrainCart ~= nil and ADS_OilDrainCart.blocksHolderAction(activatable) then return false end
                return superFunc(activatable)
            end)
    end
    -- Super strength bypasses a vehicle's ordinary pickup check. Connected
    -- charger leads still forbid lifting through the hands' physics path.
    if HandToolHands ~= nil and HandToolHands.getCanPickUpNode ~= nil then
        HandToolHands.getCanPickUpNode = Utils.overwrittenFunction(HandToolHands.getCanPickUpNode,
            function(hands, superFunc, node)
                local object = node ~= nil and node ~= 0 and g_currentMission ~= nil
                    and g_currentMission:getNodeObject(node) or nil
                if ADS_MobileCharger.getIsConnected(object) then return false end
                if ADS_MainsCord ~= nil and ADS_MainsCord.blocksMovement(object) then return false end
                if ADS_OilDrainCart ~= nil and ADS_OilDrainCart.getIsMoving(object) then return false end
                -- An open (or opening/closing) tool case stays on the ground, super strength included.
                if ADS_ToolCase ~= nil and ADS_ToolCase.blocksPickup ~= nil and ADS_ToolCase.blocksPickup(object) then
                    return false
                end
                -- A loaded service cart has to be pushed, super strength included.
                if ADS_FieldServiceSkid ~= nil and ADS_FieldServiceSkid.blocksPickup ~= nil
                    and ADS_FieldServiceSkid.blocksPickup(object) then
                    return false
                end
                return superFunc(hands, node)
            end)
    end

    -- Wake the case interaction and charger display after holder changes.
    local function onHolderChanged(holder)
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
    HandToolHolder.setPlayerInRange = Utils.overwrittenFunction(HandToolHolder.setPlayerInRange, notifyAfter)
    HandToolHolder.onDropHandTool = Utils.overwrittenFunction(HandToolHolder.onDropHandTool,
        function(holder, superFunc, handTool, ...)
            local result = superFunc(holder, handTool, ...)
            if result == handTool and handTool ~= nil then M.onHandToolTaken(holder, handTool) end
            onHolderChanged(holder)
            return result
        end)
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
    elseif toolKind == "chainOilBottle" then
        return g_i18n:getText("ads_oiler_refill")
    elseif toolKind == "greaseGun" then
        return g_i18n:getText(ensureSpec(handTool).isLeverOiler and "ads_oiler_action" or "ads_grease_gun_action")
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

local function updateFilterDust(handTool, dt, vehicle, dust)
    local spec = ensureSpec(handTool)
    if vehicle == nil and spec.filterDust == nil then return end
    local x, y, z, nx, ny, nz
    if vehicle ~= nil then
        x, y, z = spec.raycastHitX, spec.raycastHitY, spec.raycastHitZ
        nx, ny, nz = spec.raycastHitNX, spec.raycastHitNY, spec.raycastHitNZ
        if x == nil or handTool:getCarryingPlayer() ~= g_localPlayer then
            -- A listen server knows the remote carrier's target, but not their hit point.
            x, y, z = getWorldTranslation(vehicle.rootNode)
            y = y + (vehicle.size ~= nil and vehicle.size.height or 0.15)
            nx, ny, nz = 0, 1, 0
        end
    end
    spec.filterDust = ADS_Consumables.updateAirFilterDustPresentation(spec.filterDust, dt, dust, x, y, z, nx, ny, nz)
    if spec.filterDust ~= nil then handTool:raiseActive() end
end

-- Radiator / air intake dust: fan dust puffs at the hit point, blown sideways across the
-- air jet. A listen server has no hit point of a remote carrier: the radiator zone stands in.
local blowOutAirflow = {0, 0, 0}
local function updateBlowOutDust(handTool, dt, vehicle, dust)
    local spec = ensureSpec(handTool)
    if vehicle == nil and spec.blowOutDust == nil then return end
    local x, y, z, nx, ny, nz
    local airflow
    if vehicle ~= nil then
        x, y, z = spec.raycastHitX, spec.raycastHitY, spec.raycastHitZ
        nx, ny, nz = spec.raycastHitNX, spec.raycastHitNY, spec.raycastHitNZ
        local gx, gy, gz
        if spec.raycastNode ~= nil and spec.raycastNode ~= 0 then gx, gy, gz = getWorldTranslation(spec.raycastNode) end
        if x == nil or handTool:getCarryingPlayer() ~= g_localPlayer then
            local zones = ADS_ServicePoints ~= nil and ADS_ServicePoints.getBlowOutZones ~= nil
                and ADS_ServicePoints.getBlowOutZones(vehicle) or nil
            local sphere = zones ~= nil and (zones.radiator or zones.airIntake) or nil
            if sphere ~= nil then
                x, y, z = ADS_ServicePoints.getOffsetPosition(vehicle, sphere[1].offset)
            else
                x, y, z = getWorldTranslation(vehicle.rootNode)
            end
            nx, ny, nz = 0, 1, 0
        end
        if gx ~= nil then
            local ax, ay, az = x - gx, y - gy, z - gz
            local length = math.sqrt(ax * ax + ay * ay + az * az)
            if length > 0.000001 then
                blowOutAirflow[1], blowOutAirflow[2], blowOutAirflow[3] = ax / length, ay / length, az / length
                airflow = blowOutAirflow
            end
        end
        if airflow == nil then
            blowOutAirflow[1], blowOutAirflow[2], blowOutAirflow[3] = -(nx or 0), -(ny or 1), -(nz or 0)
            airflow = blowOutAirflow
        end
        dust = math.min(dust or 0, 1)
    end
    spec.blowOutDust = ADS_Consumables.updateAirFilterDustPresentation(spec.blowOutDust, dt, vehicle ~= nil and dust or nil,
        x, y, z, nx, ny, nz, airflow or blowOutAirflow)
    if spec.blowOutDust ~= nil then handTool:raiseActive() end
end

local function stopAirBlowerDust(handTool, dt)
    local spec = ensureSpec(handTool)
    if spec.dustParticleSystem ~= nil then ParticleUtil.setEmittingState(spec.dustParticleSystem, false) end
    resetDustEmitterPosition(handTool)
    updateFilterDust(handTool, dt)
    updateBlowOutDust(handTool, dt)
end

-- ----------------------------------------------------------
--                       JUMPER CABLES
-- ----------------------------------------------------------

local function usesStoredClampMesh(holder)
    local vehicle = holder.parent
    return (ADS_FieldServiceSkid ~= nil and ADS_FieldServiceSkid.isStation(vehicle))
        or (ADS_MobileCharger ~= nil and ADS_MobileCharger.isPortable(vehicle))
end

local function updateJumperCablesVisibility(handTool)
    local spec = ensureSpec(handTool)
    if spec.toolKind ~= "jumperCables" or not handTool.isClient or ADS_Utils.isHeadlessServer() then
        return
    end

    local tethered = handTool.spec_tethered
    local holder = tethered ~= nil and tethered.attachedHolder or nil
    local isStored = spec.isMobileChargerCables and holder ~= nil and holder:getHandTool() == handTool
    local connectedA = spec.connectedVehicleA ~= nil or spec.pendingJumperVehicleAId ~= nil
    local connectedB = spec.connectedVehicleB ~= nil or spec.pendingJumperVehicleBId ~= nil
    local isChargerConnected = spec.isMobileChargerCables and connectedA
    -- The BS 140 and service stations have their own parked pair of clamps.
    local hideStoredHandClamps = isStored and usesStoredClampMesh(holder)
    isStored = isStored and not isChargerConnected

    if spec.leftPairNode ~= nil and spec.leftPairNode ~= 0 then
        setVisibility(spec.leftPairNode, not hideStoredHandClamps
            and (isStored or (not isChargerConnected and not connectedA)))
    end

    if spec.rightPairNode ~= nil and spec.rightPairNode ~= 0 then
        setVisibility(spec.rightPairNode, not hideStoredHandClamps
            and (isStored or (not isChargerConnected and not connectedB)))
    end
    if spec.stowedLeads ~= nil and spec.stowedLeads ~= 0 then
        setVisibility(spec.stowedLeads, not connectedA and not connectedB)
    end
end

local function getMobileChargerSource(handTool)
    local tethered = handTool ~= nil and handTool.spec_tethered or nil
    local holder = tethered ~= nil and tethered.attachedHolder or nil
    return holder ~= nil and holder.parent or nil
end

local function isPowerVehicleExcluded(vehicle)
    -- A loose part or standalone charger may report no implement simulation.
    -- Only motor vehicles have an ADS electrical system to opt out of.
    return vehicle ~= nil and vehicle.spec_AdvancedDamageSystem ~= nil
        and vehicle.getIsADSExcluded ~= nil and vehicle:getIsADSExcluded()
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

local function findJumperNode(node, name)
    if node == nil or node == 0 then return nil end
    if getName(node) == name then return node end
    for i = 0, getNumOfChildren(node) - 1 do
        local found = findJumperNode(getChildAt(node, i), name)
        if found ~= nil then return found end
    end
    return nil
end

local function removeJumperRopes(spec)
    for _, cable in pairs(spec.jumperRopes or {}) do
        ADS_Cables.deleteCable(cable)
    end
    spec.jumperRopes = nil
    spec.jumperClipPoints = nil
end

local function makeJumperEndpoint(handTool, spec, slot, clampName, side)
    local cfg = ADS_Config.HAND_TOOLS.MOBILE_CHARGER
    local clamp = findJumperNode(getObjectRootNode(handTool), clampName)
    clamp = findJumperNode(clamp, "cableEnd") or clamp
    local function getConnected()
        if slot == "A" then return spec.connectedVehicleA end
        return spec.connectedVehicleB
    end
    return function()
        if handTool.isDeleted then return nil end
        local connected = getConnected()
        if connected ~= nil then
            local point = ADS_Cables.getVehicleClipPoint(connected, spec.jumperClipPoints[slot], cfg)
            spec.jumperClipPoints[slot] = point
            if point == nil then return nil end
            return localToWorld(getObjectRootNode(connected), point.x + side * cfg.CLIP_SPREAD, point.y, point.z)
        end
        spec.jumperClipPoints[slot] = nil
        if clamp == nil or not entityExists(clamp) then return nil end
        local o = cfg.CLAMP_OFFSET
        return localToWorld(clamp, o[1], o[2], o[3])
    end, function()
        local connected = getConnected()
        if connected ~= nil then
            local root = getObjectRootNode(connected)
            if root ~= nil and entityExists(root) then
                return localDirectionToWorld(root, 0, -1, 0)
            end
            return nil
        end
        if clamp == nil or not entityExists(clamp) then return nil end
        local d = cfg.CLAMP_EXIT_DIRECTION
        return localDirectionToWorld(clamp, d[1], d[2], d[3])
    end
end

local function updateJumperRopes(handTool, spec)
    if not handTool.isClient or spec.isMobileChargerCables or ADS_Cables == nil then return end
    if spec.connectedVehicleA == nil and spec.connectedVehicleB == nil then
        removeJumperRopes(spec)
        return
    end

    -- Keep presentation alive for observers and after the tool is dropped.
    -- Smooth endpoint movement itself uses the existing ADS_Cables update.
    handTool:raiseActive()
    if spec.jumperRopes ~= nil then return end
    local cfg = ADS_Config.HAND_TOOLS.MOBILE_CHARGER
    spec.jumperRopes, spec.jumperClipPoints = {}, {}
    for _, data in ipairs({ { "pos", "aRedLeft", "aRedRight", 1, cfg.COLOR_POS },
        { "neg", "aBlackLeft", "aBlackRight", -1, cfg.COLOR_NEG } }) do
        local getStart, getStartDirection = makeJumperEndpoint(handTool, spec, "A", data[2], data[4])
        local getEnd, getEndDirection = makeJumperEndpoint(handTool, spec, "B", data[3], data[4])
        spec.jumperRopes[data[1]] = ADS_Cables.createCable({
            kind = ADS_Cables.KIND.ROPE,
            adaptive = true,
            color = data[5],
            diameterScale = cfg.CABLE_DIAMETER_SCALE,
            startLeadLength = cfg.CABLE_END_LEAD_LENGTH,
            endLeadLength = cfg.CABLE_END_LEAD_LENGTH,
            getStart = getStart,
            getEnd = getEnd,
            getStartDirection = getStartDirection,
            getEndDirection = getEndDirection,
            getFloorIgnoreObjects = function()
                return spec.connectedVehicleA, spec.connectedVehicleB
            end
        })
    end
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

-- The field service skid carries longer leads than the mobile charger.
local function getMobileChargerMaxDistance(source)
    local config = ADS_Config or {}
    if source ~= nil and ADS_FieldServiceSkid ~= nil and ADS_FieldServiceSkid.isStation(source) then
        return (config.FIELD_SERVICE_SKID or {}).CHARGER_MAX_CONNECTION_DISTANCE or 12.0
    end
    return (config.HAND_TOOLS or {}).MOBILE_CHARGER_MAX_CONNECTION_DISTANCE or 8.0
end

local function showToolNotice(text, kind, duration)
    if text == nil or g_currentMission == nil then return end
    if ADS_Hud ~= nil and ADS_Hud.showToolNotice ~= nil then
        ADS_Hud.showToolNotice(text, duration or 2200, kind)
    elseif ADS_Utils == nil or ADS_Utils.isHeadlessServer == nil or not ADS_Utils.isHeadlessServer() then
        g_currentMission:showBlinkingWarning(text, duration or 2200)
    end
end

local function getMobileChargerRangeText(source)
    local distance = getMobileChargerMaxDistance(source)
    local amount = ADS_Units.isMetric() and string.format("%g", distance) or ADS_Units.number(distance, "m", 1)
    return string.format(g_i18n:getText("ads_charger_cables_too_far"), amount, ADS_Units.label("m"))
end

local function isMobileChargerInRange(source, vehicle)
    return getObjectDistance(source, vehicle) <= getMobileChargerMaxDistance(source)
end

-- The integrated Daily charger is an external supply for other batteries.
local function isDailyChargerSelfTarget(source, vehicle)
    return source ~= nil and source == vehicle and ADS_FieldServiceSkid ~= nil
        and ADS_FieldServiceSkid.isDailyServiceStation ~= nil
        and ADS_FieldServiceSkid.isDailyServiceStation(source)
end

local function getMobileChargerReleaseState(source, vehicle)
    if source == nil or source.isDeleted == true or isPowerVehicleExcluded(source)
        or vehicle.isDeleted == true
        or isDailyChargerSelfTarget(source, vehicle)
        or ADS_Electrical == nil or not ADS_Electrical.isValidMobileChargerTarget(vehicle) then
        return "jumperSync"
    end

    if ADS_ConsumablePack ~= nil and ADS_ConsumablePack.isPack(vehicle) then
        if ADS_ConsumablePack.getChargerSource(vehicle) ~= source then return "jumperSync" end
    elseif not ADS_Electrical.isMobileChargerConnection(vehicle.spec_AdvancedDamageSystem.externalPowerConnection, source) then
        return "jumperSync"
    end

    local distance = getObjectDistance(source, vehicle)
    if distance == math.huge then return "jumperSync" end
    if distance > getMobileChargerMaxDistance(source) then return "jumperAutoDisconnected" end
end

--- Player reach to a charger target. Loose parts inherit the infinite
--- Vehicle.getDistanceToNode default; measure their physical position.
local function getTargetPlayerDistance(target, player)
    if ADS_ConsumablePack ~= nil and ADS_ConsumablePack.isPack(target) then
        return getObjectDistance(player, target)
    end
    if target == nil or target.getDistanceToNode == nil or player == nil or player.rootNode == nil then
        return math.huge
    end
    return target:getDistanceToNode(player.rootNode)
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

-- Bottom action card: what the primary action will do to the target.
-- Explanations such as discarded grease remain in ADS_Hud.setHandActionHint.
-- Reuse the callback/server rules to show only applicable actions.

local function getVehicleName(vehicle)
    return vehicle.getFullName ~= nil and vehicle:getFullName() or ""
end

-- Keep the complete hint for consumers that only display one string.
-- The card also receives the standalone action and the unmodified model.
local function formatHint(suffix, vehicle)
    local name = getVehicleName(vehicle)
    return string.format(g_i18n:getText("ads_hint_" .. suffix), name), nil, g_i18n:getText("ads_action_" .. suffix), name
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
    local settings = ADS_Config.HAND_TOOLS
    local maxDistance = tonumber(settings.CANISTER_GRIP_MAX_DISTANCE) or 3
    -- Vehicle.getDistanceToNode is an interaction hook: loose pallet-based
    -- parts inherit its infinite default. Measure their physical position.
    return player ~= nil and player.isDeleted ~= true and player.rootNode ~= nil
        and getObjectDistance(player, vehicle) <= maxDistance
        and canUseServiceTools(vehicle, player)
end

-- Radiator and air intake are blown out only while the gun aims into one of their zones
-- (ADS_ServicePoints.getBlowOutZones, tolerant spheres); either zone cleans both.
-- Without zone support (old tests, missing module) the whole body counts, as before.
local function isAimingAtBlowOutZone(spec, vehicle)
    if ADS_ServicePoints == nil or ADS_ServicePoints.getBlowOutZoneAt == nil then return true end
    return ADS_ServicePoints.getBlowOutZoneAt(vehicle, spec.raycastHitX, spec.raycastHitY, spec.raycastHitZ) ~= nil
end

--- "Aim at the radiator or air intake: front, top" for the vehicle's blow-out zones.
local function getBlowOutAimText(vehicle)
    local zones = ADS_ServicePoints ~= nil and ADS_ServicePoints.getBlowOutZones ~= nil
        and ADS_ServicePoints.getBlowOutZones(vehicle) or nil
    local names = {}
    for _, side in ipairs(zones ~= nil and zones.sides or {}) do
        names[#names + 1] = g_i18n:getText("ads_air_blower_zone_" .. side)
    end
    return string.format(g_i18n:getText("ads_air_blower_aim_zone"), table.concat(names, ", "))
end

local function getAirBlowerHint(vehicle, spec)
    local needsBlowOut, isAlreadyClean, _, isFilter = getAirBlowerTargetState(vehicle)
    local actionText = isFilter and g_i18n:getText("ads_air_filter_clean_action") or nil
    if needsBlowOut and not isAlreadyClean then
        if isFilter then
            spec.actionHintIcon = HINT_ICONS.airFilter
            return actionText, actionText
        end
        if spec ~= nil and not isAimingAtBlowOutZone(spec, vehicle) then return nil end
        return formatHint("blow_out", vehicle)
    end
    return nil, actionText
end

local function getAirBlowerCleanText(isFilter)
    return g_i18n:getText(isFilter and "ads_air_filter_already_clean" or "ads_air_blower_already_clean")
end

local function getJumperCablesHint(handTool, spec, vehicle)
    if spec.isMobileChargerCables then vehicle = normalizeConnectedVehicle(vehicle) end
    if vehicle == nil then return nil end
    if vehicle == spec.connectedVehicleA or vehicle == spec.connectedVehicleB then
        return formatHint("jumper_disconnect", vehicle)
    end
    if isPowerVehicleExcluded(vehicle) then return nil end

    if spec.isMobileChargerCables then
        if spec.connectedVehicleA == nil
            and ADS_Electrical ~= nil
            and ADS_Electrical.isValidMobileChargerTarget(vehicle) then
            local source = getMobileChargerSource(handTool)
            if source == nil or isPowerVehicleExcluded(source) or isDailyChargerSelfTarget(source, vehicle) then return nil end
            if not isMobileChargerInRange(source, vehicle) then
                return nil, getMobileChargerRangeText(source)
            end
            return formatHint("jumper_connect", vehicle)
        end
        return nil
    end

    local firstVehicle = spec.connectedVehicleA or spec.connectedVehicleB
    if firstVehicle == nil then
        return formatHint("jumper_connect", vehicle)
    end

    if spec.connectedVehicleA ~= nil and spec.connectedVehicleB ~= nil then
        return nil
    end

    if ADS_Electrical ~= nil and ADS_Electrical.isValidPowerPair(firstVehicle, vehicle) then
        return formatHint("jumper_connect", vehicle)
    end
    return nil
end

local updateGreaseReloadPoint

local function getActionHintText(handTool)
    local spec = ensureSpec(handTool)
    if spec.toolKind == "greaseGun" or spec.toolKind == "chainOilBottle" then
        local hasReloadPoint, actionText = updateGreaseReloadPoint(handTool, spec)
        setActionText(handTool, actionText or spec.activateText)
        if hasReloadPoint or spec.toolKind == "chainOilBottle" then return nil end
    end

    if spec.isVehicleAirGun then
        -- The air outlet point under the crosshair names the click.
        local pointLabel = ADS_ServicePointHud ~= nil and ADS_ServicePointHud.getAirGunActionLabel ~= nil
            and ADS_ServicePointHud.getAirGunActionLabel(handTool) or nil
        if pointLabel ~= nil then
            setActionText(handTool, pointLabel)
            return nil
        end
        -- Unconnected or engine off: no line at all; a press explains why.
        if getAirSupplyBlockText(handTool, spec) ~= nil then
            setActionText(handTool, spec.activateText)
            return nil
        end
    end
    local vehicle = getRaycastVehicle(handTool, getRaycastDistance())
    if spec.toolKind == "airBlower" then
        local hint, actionText, title, target = getAirBlowerHint(vehicle, spec)
        setActionText(handTool, actionText or spec.activateText)
        return hint, nil, title or actionText, target
    end
    if vehicle == nil or vehicle.spec_AdvancedDamageSystem == nil then
        return nil
    end

    -- The grease gun has no bottom line: its lubrication points carry their own labels.
    if spec.toolKind == "jumperCables" then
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
        spec.actionHintIcon = spec.isLeverOiler and "images/icons/service/leverOiler.dds" or HINT_ICONS[spec.toolKind]
        spec.actionHintText, spec.actionNoticeText, spec.actionContextText, spec.actionTargetName = getActionHintText(handTool)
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
    spec.isLeverOiler = string.find(string.lower(handTool.configFileName or ""), "leveroilerhand", 1, true) ~= nil
    spec.isOilRefill = spec.isLeverOiler or spec.toolKind == "chainOilBottle"
    spec.isMobileChargerCables = getIsMobileChargerCables(handTool)
    spec.isVehicleAirGun = getIsVehicleAirGun(handTool)
    -- Vehicle air gun: the machine whose air outlet the hose is connected to (server-owned, streamed).
    spec.airSupplyVehicle = nil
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
    spec.actionContextText, spec.actionTargetName = nil, nil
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

    -- Grease gun, owner client: the current point and how long its
    -- activity bar stays up.
    spec.greasePointName = nil
    spec.greaseDisplayUntil = 0
    spec.greaseLastShownLevel = nil
    spec.greaseAnimation = nil
    spec.greaseHose = nil
    spec.greaseUse = nil
    spec.serverGreaseUse = nil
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
        reloadCylinder = captureAnimatedPart(handTool, "reloadCylinder"),
        reloadCartridge = captureAnimatedPart(handTool, "reloadCartridge"),
        follower = captureAnimatedPart(handTool, "followerNode"),
        reloadLabels = {
            resolveMappedNode(handTool, "reloadCartridgeLizard"),
            resolveMappedNode(handTool, "reloadCartridgeOriginal"),
            resolveMappedNode(handTool, "reloadCartridgePremium")
        },
        pumping = false, elapsed = 0, queuedStrokes = 0,
        useWeight = 0,
        usePitch = math.rad(ADS_Config.HAND_TOOLS.GREASE_USE_ANIMATION.PITCH_DEGREES),
        useForward = ADS_Config.HAND_TOOLS.GREASE_USE_ANIMATION.FORWARD_METERS,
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

-- The physical item's visual is cloned after the proxy loads, including
-- when a remote player receives the parked item later than the hand tool.
function M.bindOilerVisual(handTool, grip, copy)
    local spec = ensureSpec(handTool)
    if not spec.isLeverOiler then return end
    local head = getChild(copy, "pumpHead")
    local lever, plunger = getChild(head, "lever"), getChild(head, "plunger")
    local x, y, z = getTranslation(grip)
    local rx, ry, rz = getRotation(grip)
    local px, py, pz = getTranslation(plunger)
    local stream
    if adsCanisterHandTool ~= nil and adsCanisterHandTool.createPourStream ~= nil then
        local outlet = getChild(head, "oilOutlet")
        -- The last section of the tube points up 27.5 degrees along +X.
        setDirection(outlet, math.cos(math.rad(27.5)), math.sin(math.rad(27.5)), 0, 0, 1, 0)
        stream = adsCanisterHandTool.createPourStream(outlet)
    end
    local cfg, timing = ADS_Config.HAND_TOOLS.LEVER_OILER_HAND, ADS_Config.HAND_TOOLS.GREASE_STROKE_ANIMATION
    spec.greaseAnimation = {
        node = grip, rx = rx, ry = ry, rz = rz, x = x, y = y, z = z,
        head = head, visual = copy, lever = lever, plunger = plunger, px = px, py = py, pz = pz, stream = stream,
        pumping = false, elapsed = 0, queuedStrokes = 0, useWeight = 0,
        usePitch = math.rad(cfg.WORK_PITCH_DEGREES), useForward = -cfg.WORK_FORWARD_METERS,
        pressDuration = timing.PRESS_DURATION_MS, returnDuration = timing.RETURN_DURATION_MS,
        leverAngle = math.rad(cfg.LEVER_DEGREES), tiltAngle = math.rad(1.5), forward = -0.003,
        maxQueuedStrokes = timing.MAX_QUEUED_STROKES
    }
end

local function poseAnimatedPart(part, angleZ, offsetX)
    if part ~= nil then
        setRotation(part.node, part.rx, part.ry, part.rz + (angleZ or 0))
        setTranslation(part.node, part.x + (offsetX or 0), part.y, part.z)
    end
end

local function setGreaseGunPose(animation, pressure, forward)
    setRotation(animation.node,
        animation.rx + animation.usePitch * animation.useWeight + animation.tiltAngle * pressure,
        animation.ry, animation.rz)
    setTranslation(animation.node, animation.x, animation.y, animation.z - forward)
    if animation.head ~= nil then
        local angle = animation.leverAngle * pressure
        setRotation(animation.lever, 0, 0, angle)
        -- Cam contact relative to the hinge and the vertical piston axis.
        local lift = 0.024 * math.tan(angle) - 0.021 * (1 / math.cos(angle) - 1)
        setTranslation(animation.plunger, animation.px, animation.py + lift, animation.pz)
        return
    end
    poseAnimatedPart(animation.lever, -animation.leverAngle * pressure)
    poseAnimatedPart(animation.link, -animation.linkAngle * pressure)
    poseAnimatedPart(animation.plunger, 0, -animation.plungerStroke * pressure)
end

local function resetGreaseGunAnimation(handTool)
    local animation = ensureSpec(handTool).greaseAnimation
    if animation ~= nil and animation.stream ~= nil and animation.stream.activeKey ~= nil then
        adsCanisterHandTool.resetPourStream(animation.stream)
    end
    if animation == nil or (not animation.pumping and animation.useWeight == 0) then
        return
    end

    animation.pumping = false
    animation.elapsed = 0
    animation.queuedStrokes = 0
    animation.useWeight = 0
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

local function getGreaseGunUseWeight(use)
    if use == nil then return 0 end
    local cfg = ADS_Config.HAND_TOOLS.GREASE_USE
    local duration = use.phase == "detaching" and cfg.DISCONNECT_MS or cfg.CONNECT_MS
    local t = math.max(0, math.min(use.elapsed / duration, 1))
    t = t * t * (3 - 2 * t)
    if use.phase == "detaching" then return (use.poseReleaseFrom or 0) * (1 - t) end
    local from = use.poseFrom or 0
    return from + (1 - from) * t
end

local function updateGreaseGunAnimation(handTool, dt)
    local spec = ensureSpec(handTool)
    local animation = spec.greaseAnimation
    if animation == nil then return end
    if not handTool:getIsHeld() then
        resetGreaseGunAnimation(handTool)
        return
    end
    local weight = getGreaseGunUseWeight(spec.greaseUse)
    if not animation.pumping and weight == animation.useWeight
        and (animation.stream == nil or animation.stream.activeKey == nil) then return end
    animation.useWeight = weight

    -- Only visual transforms run each frame. Carry the full elapsed time
    -- across the bounded queue, including long frames that finish a stroke.
    local duration = animation.pressDuration + animation.returnDuration
    if animation.pumping then animation.elapsed = animation.elapsed + math.max(dt or 0, 0) end
    while animation.pumping and animation.elapsed >= duration do
        if animation.queuedStrokes == 0 then
            -- A finished squeeze releases only the lever effort. Keep the
            -- session's working grip through the pauses between doses.
            animation.pumping, animation.elapsed = false, 0
            break
        end
        animation.elapsed = animation.elapsed - duration
        animation.queuedStrokes = animation.queuedStrokes - 1
    end

    local progress, pressure = 0, 0
    if animation.pumping and animation.elapsed < animation.pressDuration then
        progress = animation.elapsed / animation.pressDuration
        pressure = progress * progress * (3 - 2 * progress)
    elseif animation.pumping then
        progress = (animation.elapsed - animation.pressDuration) / animation.returnDuration
        pressure = 1 - progress * progress * (3 - 2 * progress)
    end
    local player = handTool:getCarryingPlayer()
    local firstPerson = player ~= nil and player == g_localPlayer
        and player.camera ~= nil and player.camera.isFirstPerson
    -- This model faces local -Z in its camera pose. In third person the
    -- pivot stays on the character's hand instead of sliding out of the grip.
    local forward = firstPerson and (animation.forward * pressure + animation.useForward * weight) or 0
    setGreaseGunPose(animation, pressure, forward)
    if animation.stream ~= nil then
        -- A short pressure pulse uses the existing amber oil material. Its
        -- travel is limited, so there is no ground probe or idle raycast.
        local flowing = animation.pumping and animation.elapsed <= animation.pressDuration
        adsCanisterHandTool.updatePourStream(animation.stream, flowing, "motorOil", 0.0014, 1.4, dt, false, 0, 0.13)
    end
    handTool:raiseActive()
end

-- ----------------------------------------------------------
--                     GREASE GUN HOSE
-- ----------------------------------------------------------

-- The held gun's hose uses one rounded bend followed by a straight tail. The
-- coupler end is a damped spring in world space, so the hose lags behind and
-- swings as the player moves. A held-use session uses hoseTarget to size
-- the extension, keeps the hose connected between strokes, then releases it.
-- Connection folds forward to the configured angle, shifts the bend back
-- to the outlet, then guides the straight tail forward. A single
-- quadratic arc prevents the S bends produced by blending separate curves.
-- The attached tail stays parallel to the barrel as the working pose moves.
-- The item on the ground keeps its static hose mesh.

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

-- Preserve the rest template's segment spacing and maximum reach.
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

local function getHoseBaseArm(hose, ex, ey, ez)
    local config = ADS_Config.HAND_TOOLS.GREASE_HOSE
    local dir, start = config.START_DIR, hose.start
    local x, y, z = hoseNormalize(dir[1], dir[2], dir[3])
    local projection = (ex - start[1]) * x + (ey - start[2]) * y + (ez - start[3]) * z
    return math.max(config.CONNECT_BASE_ARM, math.min(projection, hose.length * 0.45)), x, y, z
end

local function placeGreaseHose(hose, ex, ey, ez)
    local start = hose.start
    if hose.bendPoint == nil then
        local arm, x, y, z = getHoseBaseArm(hose, ex, ey, ez)
        hose.bendPoint = { start[1] + x * arm, start[2] + y * arm, start[3] + z * arm }
    end
    local h = hose.bendPoint
    local ax, ay, az, tail = hoseNormalize(ex - h[1], ey - h[2], ez - h[3])
    local trim = math.min(ADS_Config.HAND_TOOLS.GREASE_HOSE.CONNECT_BEND_ARM, tail * 0.5)
    local bx, by, bz = h[1] + ax * trim, h[2] + ay * trim, h[3] + az * trim
    local _, _, _, lead = hoseNormalize(h[1] - start[1], h[2] - start[2], h[3] - start[3])
    local _, _, _, chord = hoseNormalize(bx - start[1], by - start[2], bz - start[3])
    local arc = (lead + trim + chord) * 0.5
    local span = arc / math.max(arc + tail - trim, 1e-9)
    local px, py, pz = start[1], start[2], start[3]
    for i, segment in ipairs(hose.segments) do
        local t, qx, qy, qz = hose.params[i]
        if t < span then
            t = t / span
            local u = 1 - t
            qx = u * u * start[1] + 2 * u * t * h[1] + t * t * bx
            qy = u * u * start[2] + 2 * u * t * h[2] + t * t * by
            qz = u * u * start[3] + 2 * u * t * h[3] + t * t * bz
        else
            t = (t - span) / math.max(1 - span, 1e-9)
            qx, qy, qz = bx + (ex - bx) * t, by + (ey - by) * t, bz + (ez - bz) * t
        end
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
    placeGreaseHose(hose, rx, ry, rz)
end

local function settleHoseAxis(position, velocity, target, rate, dt, decay)
    local offset = position - target
    local c = velocity + rate * offset
    return target + (offset + c * dt) * decay, (velocity - rate * c * dt) * decay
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
            hose.bendPoint = nil
            placeGreaseHose(hose, hose.rest[1], hose.rest[2], hose.rest[3])
        end
        return
    end

    -- Simulate a small relative offset, not a world position left behind by
    -- the moving hand. Motion excites it proportionally; exact damping then
    -- settles it. This stays responsive to millimetre movements without
    -- driving the coupler straight into the travel limit.
    local step = math.max(dt or 0, 0) / 1000
    local root, rest = hose.root, hose.rest
    local wx, wy, wz = localToWorld(root, rest[1], rest[2], rest[3])
    local rate = config.RESPONSE_RATE
    local gravityRest = -config.GRAVITY / (rate * rate)
    local state = hose.state
    if state == nil then
        state = { x = 0, y = gravityRest, z = 0, vx = 0, vy = 0, vz = 0,
            lastX = wx, lastY = wy, lastZ = wz }
        hose.state = state
    end
    local dx, dy, dz = wx - state.lastX, wy - state.lastY, wz - state.lastZ
    state.lastX, state.lastY, state.lastZ = wx, wy, wz
    if dx * dx + dy * dy + dz * dz > config.TELEPORT_DISTANCE * config.TELEPORT_DISTANCE then
        -- A camera/vehicle transition is a new reference pose, not a swing.
        state.x, state.y, state.z = 0, gravityRest, 0
        state.vx, state.vy, state.vz = 0, 0, 0
    else
        local gain = config.MOTION_GAIN * rate
        state.vx, state.vy, state.vz = state.vx - dx * gain, state.vy - dy * gain, state.vz - dz * gain
    end
    local decay = math.exp(-rate * step)
    state.x, state.vx = settleHoseAxis(state.x, state.vx, 0, rate, step, decay)
    state.y, state.vy = settleHoseAxis(state.y, state.vy, gravityRest, rate, step, decay)
    state.z, state.vz = settleHoseAxis(state.z, state.vz, 0, rate, step, decay)
    local motionY = state.y - gravityRest
    local swingSquared = state.x * state.x + motionY * motionY + state.z * state.z
    local limit = config.MAX_SWING
    -- Soft saturation only affects the rendered offset. The internal state
    -- keeps settling normally instead of sticking to a clipped boundary.
    local scale = limit > 0 and limit / math.sqrt(limit * limit + swingSquared) or 0
    local ox, oy, oz = worldDirectionToLocal(root, state.x * scale,
        gravityRest + motionY * scale, state.z * scale)

    -- The end point and coupler axis in the hose's (gun model) frame. The
    -- coupler tilts with the swing so the hose does not kink at the ferrule.
    -- Transform a small vector, not a point near the map's large world
    -- coordinates: sub-millimetre motion must survive float precision loss.
    local ex, ey, ez = rest[1] + ox, rest[2] + oy, rest[3] + oz
    local start = hose.start
    local base, fx, fy, fz = getHoseBaseArm(hose, ex, ey, ez)
    hose.bendPoint = hose.bendPoint or {}
    local h = hose.bendPoint
    h[1], h[2], h[3] = start[1] + fx * base, start[2] + fy * base, start[3] + fz * base

    local use = spec.greaseUse
    if use == nil then hose.attach = 0
    elseif use.phase == "detaching" then
        hose.attach = use.releaseFrom * math.max(1 - use.elapsed / ADS_Config.HAND_TOOLS.GREASE_USE.DISCONNECT_MS, 0)
    else
        hose.attach = math.min(use.elapsed / ADS_Config.HAND_TOOLS.GREASE_USE.CONNECT_MS, 1)
    end
    if hose.attach > 0 and hose.target ~= nil and hose.target ~= 0 then
        local ux, uy, uz, tail = hoseNormalize(ex - h[1], ey - h[2], ez - h[3])
        local path = base + tail
        local middle = path * 0.5
        local rx, ry, rz = hoseNormalize(axis[1], axis[2], axis[3])
        -- The fitting sets the extension. The attached tail follows the
        -- barrel's forward axis in the moving gun frame.
        local armAtTarget = config.CONNECT_BASE_ARM
        local lx, ly, lz = start[1] + fx * armAtTarget, start[2] + fy * armAtTarget, start[3] + fz * armAtTarget
        local tx, ty, tz = worldToLocal(root, getWorldTranslation(hose.target))
        local reach = math.max(hose.length * config.REACH - armAtTarget, 0)
        local projection = (lx - tx) * rx + (ly - ty) * ry + (lz - tz) * rz
        local extension = math.max(reach * 0.5, math.min(projection, reach))
        tx, ty, tz = lx - rx * extension, ly - ry * extension, lz - rz * extension
        local forward = config.CONNECT_FORWARD_DIR
        local vx, vy, vz = forward[1], forward[2], forward[3]
        local dot = vx * rx + vy * ry + vz * rz
        vx, vy, vz = vx - dot * rx, vy - dot * ry, vz - dot * rz
        if vx * vx + vy * vy + vz * vz < 1e-9 then
            vx, vy, vz = getHoseUp(rx, ry, rz)
            local projection = vx * rx + vy * ry + vz * rz
            vx, vy, vz = vx - projection * rx, vy - projection * ry, vz - projection * rz
        end
        vx, vy, vz = hoseNormalize(vx, vy, vz)
        local angle = math.rad(config.CONNECT_BEND_DEGREES)
        local c, s = math.cos(angle), math.sin(angle)
        vx, vy, vz = rx * c + vx * s, ry * c + vy * s, rz * c + vz * s
        local bx, by, bz = start[1] + fx * middle + vx * middle,
            start[2] + fy * middle + vy * middle, start[3] + fz * middle + vz * middle
        local arm
        if hose.attach < config.CONNECT_FOLD_SHARE then
            local t = hose.attach / config.CONNECT_FOLD_SHARE
            t = t * t * (3 - 2 * t)
            arm = base + (middle - base) * t
            ux, uy, uz = hoseNormalize(ux + (vx - ux) * t, uy + (vy - uy) * t, uz + (vz - uz) * t)
            ex, ey, ez = start[1] + fx * arm + ux * (path - arm),
                start[2] + fy * arm + uy * (path - arm), start[3] + fz * arm + uz * (path - arm)
        elseif hose.attach < config.CONNECT_STRAIGHTEN_SHARE then
            local t = (hose.attach - config.CONNECT_FOLD_SHARE)
                / (config.CONNECT_STRAIGHTEN_SHARE - config.CONNECT_FOLD_SHARE)
            t = t * t * (3 - 2 * t)
            arm = middle + (config.CONNECT_BASE_ARM - middle) * t
            ex, ey, ez = bx, by, bz
        else
            local t = (hose.attach - config.CONNECT_STRAIGHTEN_SHARE) / (1 - config.CONNECT_STRAIGHTEN_SHARE)
            t = t * t * (3 - 2 * t)
            arm = config.CONNECT_BASE_ARM
            ex, ey, ez = bx + (tx - bx) * t, by + (ty - by) * t, bz + (tz - bz) * t
        end
        h[1], h[2], h[3] = start[1] + fx * arm, start[2] + fy * arm, start[3] + fz * arm
    end

    placeGreaseHose(hose, ex, ey, ez)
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
        handTool.adsAudioToolKind = spec.toolKind == "chainOilBottle" and "greaseGun" or spec.toolKind
        local loadedSamples = ADS_Audio.loadToolSamples(handTool)
        if loadedSamples ~= nil then
            spec.samples = loadedSamples
        end
    end
end

local function initializeAirBlowerResources(handTool, spec)
    if spec.toolKind ~= "airBlower" or not handTool.isClient or ADS_Utils.isHeadlessServer() then
        return
    end

    spec.airHoseEnd = resolveMappedNode(handTool, "hoseEnd")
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

local AIR_COMPRESSOR_MOTOR_SOUND = "tool.airCompressor.motor"
local VEHICLE_AIR_MOTOR_SOUND = "vehicle.serviceAir.compressor"

local function stopAirCompressorMotor(spec)
    if spec.airMotorPlaying and ADS_Audio ~= nil and not spec.airMotorOwner.isDeleted then
        ADS_Audio.resetLoop(spec.airMotorOwner, spec.airMotorSound or AIR_COMPRESSOR_MOTOR_SOUND)
    end
    spec.airMotorOwner, spec.airMotorPlaying, spec.airMotorTime, spec.airMotorSound = nil, nil, nil, nil
end

local function getAirCompressor(handTool)
    local tether = handTool.spec_tethered
    local holder = tether ~= nil and tether.attachedHolder or nil
    return holder ~= nil and holder.parent or nil
end

-- ----------------------------------------------------------
--                 VEHICLE AIR GUN (SUPPLY)
-- ----------------------------------------------------------
-- The shop blow gun is connected at a machine's air outlet (ADS_ServicePoints.getAirSupplyOffset);
-- the server keeps that machine on the held proxy, streams it to joining peers and drops it
-- when the carrier walks off (VEHICLE_AIR_GUN.MAX_DISTANCE) or the machine loses its air.
-- Air flows only while the machine's engine runs; its compressor plays muffled from the
-- machine. Clients draw the hose from the cached underbody anchor of the jumper leads.

local function isAirSupplied(handTool, spec)
    if not spec.isVehicleAirGun then
        local source = getAirCompressor(handTool)
        if ADS_FieldServiceSkid ~= nil and ADS_FieldServiceSkid.isStation(source) then
            return ADS_FieldServiceSkid.canUseToolSupply(handTool, handTool:getCarryingPlayer())
        end
        return ADS_MainsCord == nil or ADS_MainsCord.getIsPowered(source)
    end
    local vehicle = spec.airSupplyVehicle
    return vehicle ~= nil and not vehicle.isDeleted and vehicle.getIsMotorStarted ~= nil
        and vehicle:getIsMotorStarted() == true
end

--- Explain why the gun gives no air, or nil.
function getAirSupplyBlockText(handTool, spec)
    if not spec.isVehicleAirGun then
        if ADS_MainsCord == nil or ADS_MainsCord.getIsPowered(getAirCompressor(handTool)) then return nil end
        return g_i18n:getText("ads_airCompressor_noPower")
    end
    local vehicle = spec.airSupplyVehicle
    if vehicle == nil or vehicle.isDeleted then
        return g_i18n:getText("ads_air_gun_not_connected")
    end
    if vehicle.getIsMotorStarted == nil or vehicle:getIsMotorStarted() ~= true then
        return string.format(g_i18n:getText("ads_air_gun_engine_off"), vehicle.getFullName ~= nil and vehicle:getFullName() or "")
    end
    return nil
end

--- The machine whose compressor supplies the gun right now, and its sound id.
local function getAirMotorSource(handTool, spec)
    if spec.isVehicleAirGun then
        if isAirSupplied(handTool, spec) then return spec.airSupplyVehicle, VEHICLE_AIR_MOTOR_SOUND end
        return nil
    end
    if not handTool:getIsHeld() or not isAirSupplied(handTool, spec) then return nil end
    return getAirCompressor(handTool), AIR_COMPRESSOR_MOTOR_SOUND
end

local function updateAirCompressorMotor(handTool, spec, dt)
    if not handTool.isClient or ADS_Audio == nil then return end
    local compressor, sound = getAirMotorSource(handTool, spec)
    if compressor ~= spec.airMotorOwner then stopAirCompressorMotor(spec) end
    if compressor == nil or compressor.isDeleted then
        stopAirCompressorMotor(spec)
        return
    end

    local runOn = spec.isVehicleAirGun and ADS_Config.HAND_TOOLS.VEHICLE_AIR_GUN.MOTOR_RUN_ON_MS
        or ADS_Config.HAND_TOOLS.AIR_GUN.MOTOR_RUN_ON_MS
    if spec.airMotorOwner == nil or spec.activatePressed or spec.serverUseActive or spec.airMotorRemoteActive then
        spec.airMotorTime = runOn
    else
        spec.airMotorTime = math.max(spec.airMotorTime - dt, 0)
    end
    spec.airMotorOwner, spec.airMotorSound = compressor, sound
    if spec.airMotorTime > 0 then
        if not spec.airMotorPlaying then
            spec.airMotorPlaying = ADS_Audio.updateLoop(compressor, sound, {loops = 0})
        end
        handTool:raiseActive()
    elseif spec.airMotorPlaying then
        ADS_Audio.resetLoop(compressor, sound)
        spec.airMotorPlaying = false
    end
end

local function deleteVehicleAirHose(spec)
    if spec.airHose ~= nil and spec.airHoseVehicle ~= nil then
        ADS_Cables.deleteCable(spec.airHose)
        spec.airHose = nil
    end
    spec.airHoseVehicle = nil
end

--- Client: the hose from under the connected machine's body to the gun, rebuilt per machine.
local function updateVehicleAirHose(handTool, spec)
    local vehicle = spec.airSupplyVehicle
    if vehicle ~= nil and vehicle.isDeleted then vehicle = nil end
    if spec.airHose ~= nil and spec.airHoseVehicle == vehicle then return end
    deleteVehicleAirHose(spec)
    if vehicle == nil or not handTool.isClient or ADS_Cables == nil or spec.airHoseEnd == nil then return end

    local endNode = spec.airHoseEnd
    local cfg = ADS_Config.HAND_TOOLS.AIR_GUN
    local clipConfig = ADS_Config.HAND_TOOLS.MOBILE_CHARGER
    local clipPoint
    spec.airHoseVehicle = vehicle
    spec.airHose = ADS_Cables.createCable({
        kind = ADS_Cables.KIND.HOSE,
        adaptive = true,
        startLeadLength = cfg.HOSE_START_LEAD_LENGTH,
        endLeadLength = cfg.HOSE_END_LEAD_LENGTH,
        diameterScale = cfg.HOSE_DIAMETER_SCALE,
        color = {1, 1, 1}, -- use the black rubber from the hose atlas
        getFloorIgnoreObjects = function() return vehicle end,
        getStart = function()
            if vehicle.isDeleted then return nil end
            clipPoint = ADS_Cables.getVehicleClipPoint(vehicle, clipPoint, clipConfig)
            if clipPoint == nil then return nil end
            return localToWorld(vehicle.rootNode, clipPoint.x, clipPoint.y, clipPoint.z)
        end,
        getStartDirection = function()
            if vehicle.isDeleted or not entityExists(vehicle.rootNode) then return nil end
            return localDirectionToWorld(vehicle.rootNode, 0, -1, 0)
        end,
        getEnd = function()
            if not handTool.isDeleted and entityExists(endNode) then
                return getWorldTranslation(endNode)
            end
        end,
        getEndDirection = function()
            if handTool.isDeleted or not entityExists(endNode) then return nil end
            return localDirectionToWorld(endNode, 0, 0, 1)
        end
    })
end

local function resetAirBlowerHose(spec)
    stopAirCompressorMotor(spec)
    spec.airMotorRemoteActive = nil
    if spec.airHose ~= nil then
        ADS_Cables.deleteCable(spec.airHose)
        spec.airHose = nil
    end
    spec.airHoseVehicle = nil
    if spec.airHoseStowed ~= nil and entityExists(spec.airHoseStowed) then
        setVisibility(spec.airHoseStowed, true)
    end
    spec.airHoseStowed, spec.airHoseAttempted = nil, nil
end

local function updateAirBlowerHose(handTool, spec)
    if spec.isVehicleAirGun then
        updateVehicleAirHose(handTool, spec)
        return
    end
    if not handTool.isClient or spec.airHoseEnd == nil or spec.airHoseAttempted or ADS_Cables == nil
        or not handTool:getIsHeld() then
        return
    end
    local compressor = getAirCompressor(handTool)
    local startNode = resolveMappedNode(compressor, "hoseStart")
    local stowed = resolveMappedNode(compressor, "stowedHose")
    local isSkid = ADS_FieldServiceSkid ~= nil and ADS_FieldServiceSkid.isStation(compressor)
    local hasReel = false
    if isSkid then
        if ADS_Utils.isHeadlessServer() then return end
        hasReel = (ADS_FieldServiceSkid.isDailyServiceStation ~= nil and ADS_FieldServiceSkid.isDailyServiceStation(compressor))
            or (ADS_FieldServiceSkid.isServiceBody ~= nil and ADS_FieldServiceSkid.isServiceBody(compressor))
        local _, outlet = ADS_FieldServiceSkid.getToolSupply(handTool)
        startNode = outlet
    elseif stowed == nil then
        return
    end
    if startNode == nil then return end

    local endNode = spec.airHoseEnd
    local cfg = ADS_Config.HAND_TOOLS.AIR_GUN
    local diameterScale, startLeadLength = cfg.HOSE_DIAMETER_SCALE, cfg.HOSE_START_LEAD_LENGTH
    if hasReel then
        -- Allow the hose to curve just after the crown of the reel.
        diameterScale, startLeadLength = 1, 0.10
    elseif isSkid then
        diameterScale = diameterScale * ADS_Config.FIELD_SERVICE_SKID.HOSE_DIAMETER_MULTIPLIER
    end
    local coiled = not isSkid
    spec.airHoseStowed, spec.airHoseAttempted = stowed, true
    spec.airHose = ADS_Cables.createCable({
        kind = coiled and ADS_Cables.KIND.COIL or ADS_Cables.KIND.HOSE,
        adaptive = not coiled,
        guide = coiled and cfg.CASE_GUIDE or nil, guideRoot = coiled and getObjectRootNode(compressor) or nil,
        length = coiled and ADS_Config.CABLES.COIL_REST_LENGTH or nil,
        startLeadLength = coiled and cfg.COIL_START_LEAD or startLeadLength,
        endLeadLength = coiled and cfg.COIL_END_LEAD or cfg.HOSE_END_LEAD_LENGTH,
        diameterScale = coiled and 1 or diameterScale,
        color = coiled and cfg.COIL_COLOR or (hasReel and { 0.01444, 0.01600, 0.01681 } or { 1, 1, 1 }),
        materialFilename = hasReel and "objects/cables/serviceHoseMaterial.i3d" or nil,
        getFloorIgnoreObjects = function() return compressor end,
        getStartDirection = function() return localDirectionToWorld(startNode, 0, 0, 1) end,
        getEndDirection = function() return localDirectionToWorld(endNode, 0, 0, 1) end,
        getStart = function()
            if not compressor.isDeleted and entityExists(startNode) then
                return getWorldTranslation(startNode)
            end
        end,
        getEnd = function()
            if not handTool.isDeleted and entityExists(endNode) then
                return getWorldTranslation(endNode)
            end
        end
    })
    if spec.airHose ~= nil and stowed ~= nil then setVisibility(stowed, false) end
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

    spec.isPhysicalJumperCables = handTool.getCanisterVehicle ~= nil
    spec.leftPairNode = resolveMappedNode(handTool, "leftPair")
    spec.rightPairNode = resolveMappedNode(handTool, "rightPair")
    spec.stowedLeads = findJumperNode(getObjectRootNode(handTool), "stowedLeads")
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
    if self.isServer and (filename == LEGACY_GREASE_GUN_FILENAME or filename == LEGACY_AIR_BLOWER_FILENAME) then
        self.canBeSaved = false
        ADS_Canisters.deleteProxyDeferred(self)
    elseif self.isServer and savegame ~= nil and filename == LEGACY_JUMPER_CABLES_FILENAME then
        spec.migrateJumperCables = true
    end
end

function M:onRegistered()
    if ensureSpec(self).migrateJumperCables then self:raiseActive() end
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
    if handTool.isServer then
        connectedPowerTools[handTool] = (spec.connectedVehicleA ~= nil or spec.connectedVehicleB ~= nil) and spec or nil
    end
    if ADS_MobileCharger ~= nil then ADS_MobileCharger.onCableStateChanged(handTool) end

    if g_server ~= nil then
        ADS_JumperCablesEvent.broadcastState(handTool, state, targetVehicle, spec.connectedVehicleA, spec.connectedVehicleB)
    end

    if handTool.isClient then
        handTool:applyJumperCablesState(state, targetVehicle, spec.connectedVehicleA, spec.connectedVehicleB)
    end
end

--- The electrical solve has already cut power at both endpoints.
function M.onJumperPairOutOfRange(vehicleA, vehicleB)
    for tool, spec in pairs(connectedPowerTools) do
        local first, second = spec.connectedVehicleA, spec.connectedVehicleB
        if not spec.isMobileChargerCables
            and ((first == vehicleA and second == vehicleB) or (first == vehicleB and second == vehicleA)) then
            spec.connectedVehicleA, spec.connectedVehicleB = nil, nil
            broadcastJumperCablesState(tool, "jumperAutoDisconnected", nil)
        end
    end
end

--- Server exclusion releases electrical connections and tool endpoints together.
--- Track selected clamps too, since a single clamp has no electrical connection.
function M.disconnectVehiclePower(vehicle)
    if vehicle == nil or not vehicle.isServer then return end
    for tool, spec in pairs(connectedPowerTools) do
        local first, second = spec.connectedVehicleA, spec.connectedVehicleB
        local source = spec.isMobileChargerCables and getMobileChargerSource(tool) or nil
        if first == vehicle or second == vehicle or source == vehicle then
            if spec.isMobileChargerCables then
                if first ~= nil then ADS_Electrical.clearMobileChargerConnection(first, source) end
            elseif areVehiclesExternallyConnected(first, second) then
                ADS_Electrical.clearExternalPowerConnection(first, second)
            end
            spec.connectedVehicleA, spec.connectedVehicleB = nil, nil
            broadcastJumperCablesState(tool, "jumperSync", nil)
            if spec.isMobileChargerCables then tool:raiseActive() end
        end
    end
end

--- Native holder transfers validate and synchronize possession. Connected
--- clamps are parked at their charger so the player has free hands and the
--- stock tether no longer measures player distance. Only this automatic
--- transfer preserves power; a normal manual return still disconnects.
function M.onHandToolStored(holder, handTool)
    local spec = handTool ~= nil and handTool[SPEC_NAME] or nil
    if spec == nil or not spec.isMobileChargerCables
        or handTool.spec_tethered == nil or handTool.spec_tethered.attachedHolder ~= holder
        or holder:getHandTool() ~= handTool then
        return
    end
    if handTool.isServer and not spec.parkingChargerCables
        and (spec.connectedVehicleA ~= nil or spec.connectedVehicleB ~= nil) then
        if spec.connectedVehicleA ~= nil then
            ADS_Electrical.clearMobileChargerConnection(spec.connectedVehicleA, holder.parent)
        end
        spec.connectedVehicleA, spec.connectedVehicleB = nil, nil
        broadcastJumperCablesState(handTool, "jumperStored", nil)
    end
    updateJumperCablesVisibility(handTool)
end

--- Taking parked clamps at the charger releases the vehicle connection.
--- Client holder callbacks never change electrical state themselves.
function M.onHandToolTaken(holder, handTool)
    local spec = handTool ~= nil and handTool[SPEC_NAME] or nil
    if spec == nil or not spec.isMobileChargerCables
        or handTool.spec_tethered == nil or handTool.spec_tethered.attachedHolder ~= holder then
        return
    end
    if usesStoredClampMesh(holder) then
        updateJumperCablesVisibility(handTool)
    end
    if not handTool.isServer or spec.connectedVehicleA == nil then return end
    local vehicle = spec.connectedVehicleA
    ADS_Electrical.clearMobileChargerConnection(vehicle, holder.parent)
    spec.connectedVehicleA, spec.connectedVehicleB = nil, nil
    broadcastJumperCablesState(handTool, "jumperDisconnected", vehicle)
end

local function parkConnectedChargerCables(handTool, spec)
    if not handTool.isServer or not spec.isMobileChargerCables or spec.connectedVehicleA == nil then return end
    local tethered = handTool.spec_tethered
    local holder = tethered ~= nil and tethered.attachedHolder or nil
    if holder == nil or holder:getHandTool() == handTool or handTool.setHolder == nil then return end
    -- Local guard for the synchronous store callback; possession itself uses
    -- the native holder event, with no new saved or streamed field.
    spec.parkingChargerCables = true
    handTool:setHolder(holder)
    spec.parkingChargerCables = nil
end

local function updateConnectedChargerCables(handTool, spec, dt)
    local target = spec.connectedVehicleA
    local source = getMobileChargerSource(handTool)
    local releaseState = getMobileChargerReleaseState(source, target)
    if releaseState ~= nil then
        ADS_Electrical.clearMobileChargerConnection(target, source)
        spec.connectedVehicleA = nil
        spec.looseBatteryChargeMs = 0
        broadcastJumperCablesState(handTool, releaseState, nil)
        return
    end

    -- Keep cleanup active even while the tool is parked or the carrier is remote.
    handTool:raiseActive()
    parkConnectedChargerCables(handTool, spec)
    -- A loose battery has no electrical tick of its own.
    if ADS_ConsumablePack ~= nil and ADS_ConsumablePack.isPack(target) then
        spec.looseBatteryChargeMs = (spec.looseBatteryChargeMs or 0) + dt
        if spec.looseBatteryChargeMs >= (ADS_Config.ELECTRICAL.LOOSE_BATTERY_CHARGE_INTERVAL_MS or 1000) then
            ADS_Electrical.chargeLooseBatteryServer(target, spec.looseBatteryChargeMs / 1000)
            spec.looseBatteryChargeMs = 0
        end
    else
        spec.looseBatteryChargeMs = 0
    end
end

-- ----------------------------------------------------------
--                         AIR BLOWER
-- ----------------------------------------------------------

-- The AC-100 tops up its receiver when a powered gun is taken, when
-- supply returns to a held gun and when blowing stops. Run this on the
-- server even if the carrier is remote and no audio is playing here.
function M.startCompressorRefill(tool)
    local spec = tool[SPEC_NAME]
    if not spec or spec.toolKind ~= "airBlower" or spec.isVehicleAirGun or not getAirCompressor(tool)
        or not tool:getIsHeld() or not isAirSupplied(tool, spec) then return false end
    spec.refillUntil = g_time + ADS_Config.HAND_TOOLS.AIR_GUN.MOTOR_RUN_ON_MS
    return true
end

--- The AC-100 draws power while blowing and briefly refilling its receiver.
--- This also works on a dedicated server, where the motor sound never plays.
function M.isCompressorRunning(tool)
    local spec = tool[SPEC_NAME]
    if spec == nil or spec.toolKind ~= "airBlower" or spec.isVehicleAirGun or not tool:getIsHeld() then return false end
    if spec.serverUseActive then return true end
    return spec.refillUntil ~= nil and g_time < spec.refillUntil, spec.refillUntil
end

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

    local wasActive = spec.serverUseActive
    -- No air without a connected machine whose engine runs or a powered compressor.
    spec.serverUseActive = isActive == true and isAirSupplied(self, spec)
    if wasActive and not spec.serverUseActive then
        spec.refillUntil = nil
        M.startCompressorRefill(self)
    end
    if wasActive ~= spec.serverUseActive and ADS_Electricity then ADS_Electricity.toolChanged(self) end
    if wasActive ~= spec.serverUseActive and spec.airHoseEnd ~= nil and g_server ~= nil then
        g_server:broadcastEvent(ADS_HandToolSyncEvent.new(self,
            spec.serverUseActive and "airMotorStart" or "airMotorStop"), false, connection, self)
    end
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

    M.setAirBlowerActiveServer(self, true, connection)
    if not spec.serverUseActive then
        spec.serverTargetVehicle = nil
        return false
    end

    -- A part keeps its identity even when attached to a vehicle or carrier.
    local vehicle = targetVehicle
    if vehicle == nil or (vehicle.getAirFilterCleaningState == nil and vehicle.spec_AdvancedDamageSystemImplement == nil) then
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

    -- A remote gun names only the vehicle: check that its carrier stands near a blow-out zone.
    if not isFilter and ADS_ServicePoints ~= nil and ADS_ServicePoints.getBlowOutZoneDistance ~= nil then
        local player = self.getCarryingPlayer ~= nil and self:getCarryingPlayer() or nil
        local px, py, pz
        if player ~= nil and player.rootNode ~= nil and player.rootNode ~= 0 then
            px, py, pz = getWorldTranslation(player.rootNode)
        end
        local distance = ADS_ServicePoints.getBlowOutZoneDistance(vehicle, px, py, pz)
        local zones = ADS_Config.SERVICE_POINTS.BLOW_OUT_ZONES
        if distance == nil or distance > getRaycastDistance() + (tonumber(zones.SERVER_TOLERANCE) or 2.0) then
            spec.serverTargetVehicle = nil
            return false
        end
    end

    spec.serverTargetVehicle = vehicle
    return true
end

-- ----------------------------------------------------------
--                VEHICLE AIR GUN (CONNECTION)
-- ----------------------------------------------------------

--- Server: the l10n key why the gun cannot connect at this machine's air outlet, or nil.
local function getAirSupplyConnectBlock(handTool, vehicle, player)
    if vehicle == nil or vehicle.isDeleted or vehicle.spec_AdvancedDamageSystem == nil
        or player == nil or player.isDeleted == true or player.rootNode == nil
        or ADS_ServicePoints == nil or not ADS_ServicePoints.canAccess(vehicle, player)
        or ADS_VehicleProfile == nil or not ADS_VehicleProfile.hasServiceAir(vehicle) then
        return "ads_service_point_unavailable"
    end
    -- Measured from the body, not the outlet: a gun taken through the inspection wheel
    -- connects from where the player stands; the HUD offers the outlet only within reach.
    local px, py, pz = getWorldTranslation(player.rootNode)
    local distance = ADS_Utils.getDistanceToVehicleBounds(vehicle, px, py, pz)
    local reach = ADS_Config.SERVICE_POINTS.USE_DISTANCE + ADS_Config.HAND_TOOLS.VEHICLE_AIR_GUN.CONNECT_SERVER_TOLERANCE
    if distance == nil or distance > reach then
        return "ads_vehicle_toolbox_too_far"
    end
    return nil
end

--- Server: connect to (or with nil, release) a machine and tell every peer.
local function setAirSupplyServer(handTool, spec, vehicle, state)
    spec.airSupplyVehicle = vehicle
    spec.airSupplyCheckMs = 0
    if spec.serverUseActive and not isAirSupplied(handTool, spec) then
        M.setAirBlowerActiveServer(handTool, false)
    end
    if g_server ~= nil then
        g_server:broadcastEvent(ADS_HandToolSyncEvent.new(handTool, state, vehicle), false, nil, handTool)
    end
    if handTool.isClient then
        handTool:applyAirSupplyState(state, vehicle)
    end
    handTool:raiseActive()
end

local function sendAirSupplyRefusal(handTool, connection, textKey, vehicle)
    if connection ~= nil then
        connection:sendEvent(ADS_HandToolSyncEvent.new(handTool, "airSupplyRefused:" .. textKey, vehicle))
    elseif handTool.isClient then
        handTool:showAirSupplyRefusal(textKey)
    end
end

--- Server: airConnect (at the target's outlet), airDisconnect, airDisconnectStore (then into
--- the machine's tool box through its own store rules and feedback).
function M:handleAirSupplyRequestServer(state, targetVehicle, connection)
    local spec = ensureSpec(self)
    if not self.isServer or not spec.isVehicleAirGun then return false end
    local player = self.getCarryingPlayer ~= nil and self:getCarryingPlayer() or nil
    if player == nil then return false end
    if state == "airConnect" then
        local block = getAirSupplyConnectBlock(self, targetVehicle, player)
        if block ~= nil then
            sendAirSupplyRefusal(self, connection, block, targetVehicle)
            return false
        end
        if spec.airSupplyVehicle ~= targetVehicle then
            setAirSupplyServer(self, spec, targetVehicle, "airSupplyConnected")
        end
        return true
    end
    if state ~= "airDisconnect" and state ~= "airDisconnectStore" then return false end
    local vehicle = spec.airSupplyVehicle
    if vehicle == nil then return false end
    setAirSupplyServer(self, spec, nil, "airSupplyDisconnected")
    if state == "airDisconnectStore" and not vehicle.isDeleted and ADS_VehicleToolBox ~= nil then
        ADS_VehicleToolBox.requestServer(vehicle, player, ADS_VehicleToolBox.ACTION_STORE, connection)
    end
    return true
end

--- Server: drop the connection when the carrier walks off or the machine loses its air.
--- Checked on VEHICLE_AIR_GUN.RANGE_CHECK_MS; a connected gun stays active for this.
local function updateAirSupplyServer(handTool, spec, dt)
    if not handTool.isServer or not spec.isVehicleAirGun or spec.airSupplyVehicle == nil then return end
    handTool:raiseActive()
    local cfg = ADS_Config.HAND_TOOLS.VEHICLE_AIR_GUN
    spec.airSupplyCheckMs = (spec.airSupplyCheckMs or 0) + dt
    if spec.serverUseActive and not isAirSupplied(handTool, spec) then
        M.setAirBlowerActiveServer(handTool, false)
    end
    if spec.airSupplyCheckMs < cfg.RANGE_CHECK_MS then return end
    spec.airSupplyCheckMs = 0
    local vehicle = spec.airSupplyVehicle
    local player = handTool.getCarryingPlayer ~= nil and handTool:getCarryingPlayer() or nil
    local lost = vehicle.isDeleted or player == nil or player.rootNode == nil
        or ADS_VehicleProfile == nil or not ADS_VehicleProfile.hasServiceAir(vehicle)
    if not lost then
        local px, py, pz = getWorldTranslation(player.rootNode)
        local distance = ADS_Utils.getDistanceToVehicleBounds(vehicle, px, py, pz)
        lost = distance == nil or distance > cfg.MAX_DISTANCE
    end
    if lost then
        setAirSupplyServer(handTool, spec, nil, "airSupplyLost")
    end
end

--- All peers: the server's connection state. airSupplySync restores it for a joining peer
--- without the coupler click.
function M:applyAirSupplyState(state, vehicle)
    local spec = ensureSpec(self)
    if not spec.isVehicleAirGun then return end
    local previous = spec.airSupplyVehicle
    local connected = state == "airSupplyConnected" or state == "airSupplySync"
    spec.airSupplyVehicle = connected and vehicle or nil
    spec.airSupplyPendingId = nil
    if self.isClient then
        updateVehicleAirHose(self, spec)
        if spec.airSupplyVehicle == nil then stopAirCompressorMotor(spec) end
        if ADS_Audio ~= nil and state == "airSupplyConnected" then
            ADS_Audio.play(self, "tool.airGun.connect")
        elseif ADS_Audio ~= nil and previous ~= nil and not connected then
            ADS_Audio.play(self, "tool.airGun.disconnect")
        end
        if state == "airSupplyLost" and previous ~= nil and g_localPlayer ~= nil
            and self:getCarryingPlayer() == g_localPlayer then
            showToolNotice(string.format(g_i18n:getText("ads_air_gun_hose_off"),
                previous.getFullName ~= nil and previous:getFullName() or ""), "stopped", 2500)
        end
    end
    self:raiseActive()
end

function M:showAirSupplyRefusal(textKey)
    if self.isClient and g_currentMission ~= nil and g_i18n:hasText(textKey) then
        showToolNotice(g_i18n:getText(textKey))
    end
end

--- Owner client: ask the server to connect (state airConnect, the target machine),
--- disconnect (airDisconnect) or disconnect and store (airDisconnectStore).
function M.requestAirSupply(handTool, state, vehicle)
    if handTool == nil or handTool.isDeleted then return false end
    if handTool.isServer then
        return M.handleAirSupplyRequestServer(handTool, state, vehicle, nil)
    end
    ADS_HandToolSyncEvent.send(handTool, state, vehicle)
    return true
end

function M.isVehicleAirGun(handTool)
    local spec = handTool ~= nil and not handTool.isDeleted and handTool[SPEC_NAME] or nil
    return spec ~= nil and spec.isVehicleAirGun == true
end

--- The machine a vehicle air gun is connected to, or nil.
function M.getAirSupplyVehicle(handTool)
    local spec = handTool ~= nil and not handTool.isDeleted and handTool[SPEC_NAME] or nil
    local vehicle = spec ~= nil and spec.airSupplyVehicle or nil
    if vehicle ~= nil and vehicle.isDeleted then return nil end
    return vehicle
end

-- ----------------------------------------------------------
--                         GREASE GUN
-- ----------------------------------------------------------

-- With the gun in hand the service point HUD shows the vehicle's lubrication
-- points (ADS_ServicePoints.getLubricationPointOffset). Holding the primary
-- action on the aimed point connects the coupler, then the server pumps
-- grease (GREASE_STROKE_GRAMS, bigger for big points: getGreaseStrokeGrams)
-- at GREASE_USE.STROKE_INTERVAL_MS intervals from the gun
-- into that one point and streams the new level. The server checks the reach
-- to the point itself; grease rules come from ADS_Consumables (addGrease).
-- Tillage points stay full until wear is modeled, and accept one stroke per use.
-- The physical gun (greaseGunItem.xml) holds its grease as a fill unit in
-- grams, one grease fill type per quality tier; it is bought
-- empty and loaded from a cartridge (greaseCartridge.xml) or from a box of
-- cartridges (greaseCartridgeBox.xml / greaseCartridgeBox5.xml, any vehicle
-- with the ADS_GreaseBox specialization). The retired inventory-only hand
-- tool is removed on load and cannot supply grease without a physical item.

local GREASE_FILL_UNIT = 1
local GREASE_CARTRIDGE_XML = "objects/greasecartridge/greasecartridge.xml"
local GREASE_TIER_INDEX = { LIZARD = 1, ORIGINAL = 2, PREMIUM = 3 }
local GREASE_TIER_BY_INDEX = { "LIZARD", "ORIGINAL", "PREMIUM" }
local GREASE_ACTIVITY_ICON = "workshop_lubrication.dds"
M.CHAIN_ACTIVITY_ICON = "images/icons/service/consumables/oilChain.dds"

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

-- Reach is measured to the lubrication point itself (isLubricationPointWithinReach).
-- Vehicle.getDistanceToNode is not a physical distance: Enterable returns the distance
-- to the cab door only inside its interactionRadius, and math.huge otherwise (and for
-- every non-enterable vehicle), so a point far from the door on a big machine
-- (ROPA Tiger front axle) was refused although the player stood right at it.
local function isGreaseVehicleInReach(vehicle, player)
    return vehicle ~= nil and not vehicle.isDeleted and player ~= nil and player.rootNode ~= nil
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

local function getItemGrease(item, isOiler)
    local grams = item:getFillUnitFillLevel(GREASE_FILL_UNIT) or 0
    local capacity = item:getFillUnitCapacity(GREASE_FILL_UNIT) or 0
    local fillTypeIndex = item:getFillUnitFillType(GREASE_FILL_UNIT)
    if isOiler then
        local oil = g_fillTypeManager:getFillTypeIndexByName("ADS_CHAIN_OIL")
        if oil == nil or oil == FillType.UNKNOWN or fillTypeIndex ~= oil or grams <= 0 then
            return 0, capacity, nil, nil
        end
        -- Reuse the existing payload and wear calibration. No cartridge
        -- grade is selectable for this tool.
        return grams, capacity, ADS_Consumables.getRecommendedGreaseType("implementChainLubrication"), oil
    end
    local tier = ADS_Consumables.getGreaseTierByFillType(fillTypeIndex)
    if tier == nil then
        grams = 0
    end
    return grams, capacity, tier, fillTypeIndex
end

--- A grease gun of this mod (its lubrication points show in the service point HUD).
function M.isGreaseGun(handTool)
    local spec = handTool ~= nil and not handTool.isDeleted and handTool[SPEC_NAME] or nil
    return spec ~= nil and spec.toolKind == "greaseGun"
end

function M.isLeverOiler(handTool)
    local spec = handTool ~= nil and handTool[SPEC_NAME] or nil
    return spec ~= nil and spec.isLeverOiler == true
end

--- Grease in the gun (ml for an oiler): quantity, capacity, tier, fill type, isLimited. Without a
--- physical item there is no grease. Clients prefer the values the tool
--- streams, the parked item may lag behind.
function M.getGunGrease(handTool)
    local spec = ensureSpec(handTool)
    local item = getGunItem(handTool)
    if item == nil then
        return 0, 0, nil, nil, true
    end

    local grams, capacity, tier, fillTypeIndex = getItemGrease(item, spec.isLeverOiler)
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
    local grams, _, tier = getItemGrease(item, spec.isLeverOiler)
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

local function getCartridgeHitObject(node)
    local mission = g_currentMission
    while node ~= nil and node ~= 0 do
        local object = mission.nodeToObject[node] or mission:getNodeObject(node)
        if object ~= nil then return object end
        node = getParent(node)
    end
end

function cartridgeRaycast:onRaycast(hitActorId, x, y, z, distance, nx, ny, nz, subShapeIndex, hitShapeId)
    -- Hits are unsorted. A solid object in front of a cartridge blocks aim.
    if distance < self.distance then
        self.object = getCartridgeHitObject(hitActorId) or getCartridgeHitObject(hitShapeId)
        self.distance = distance
    end
    return true
end

local function getCartridgeRayHit(x, y, z, dx, dy, dz, distance)
    cartridgeRaycast.object = nil
    cartridgeRaycast.distance = math.huge
    local mask = CollisionFlag.DYNAMIC_OBJECT + CollisionFlag.VEHICLE + CollisionFlag.STATIC_OBJECT
        + CollisionFlag.BUILDING + CollisionFlag.TERRAIN + CollisionFlag.TREE
    raycastAll(x, y, z, dx, dy, dz, distance, "onRaycast", cartridgeRaycast, mask, false, true)
    return cartridgeRaycast.object, cartridgeRaycast.distance
end

-- The ray, nearby markers and server all refer to the item on the ground.
-- Only when pouring from the hand is that item the receiver.
local function isReloadTarget(vehicle, spec)
    if spec.toolKind == "chainOilBottle" then
        if not ADS_Canisters.isLeverOilerItem(vehicle) then return false end
    elseif spec.isLeverOiler then
        if not ADS_Canisters.isChainOilBottle(vehicle) or vehicle:getFillUnitFillLevel(GREASE_FILL_UNIT) <= 0 then return false end
    else
        return M.isGreaseCartridge(vehicle)
    end
    return not vehicle.markedForDeletion and not ADS_Canisters.isParked(vehicle)
        and vehicle.rootNode ~= nil and vehicle.rootNode ~= 0
end

--- Client: a compatible refill under the crosshair within reach, or nil.
local function findCartridgeTarget(handTool)
    local player = handTool.getCarryingPlayer ~= nil and handTool:getCarryingPlayer() or nil
    if player == nil or player.targeter == nil or getGunItem(handTool) == nil then
        return nil
    end

    local x, y, z, dx, dy, dz = player.targeter:getLastLookRay()
    if x == nil then
        return nil
    end

    local target = getCartridgeRayHit(x, y, z, dx, dy, dz, getGreaseSetting("GREASE_CARTRIDGE_REACH", 2.5))
    if isReloadTarget(target, ensureSpec(handTool)) then return target end
end

local nearbyCartridges = {}

function nearbyCartridges:onOverlap(node)
    local cartridge = getCartridgeHitObject(node)
    if isReloadTarget(cartridge, self.spec) and cartridge.rootNode ~= nil and cartridge.rootNode ~= 0 then
        self.candidates[cartridge] = true
    end
    return true
end

local function findNearbyCartridges(handTool, aimed)
    local player = handTool.getCarryingPlayer ~= nil and handTool:getCarryingPlayer() or nil
    local px, py, pz = getPlayerWorldPosition(player)
    if px == nil or player.targeter == nil or getGunItem(handTool) == nil then return nil end
    local cx, cy, cz = player.targeter:getLastLookRay()
    if cx == nil then return nil end
    local radius = ADS_Config.HAND_TOOLS.GREASE_CARTRIDGE_MARKER_DISTANCE
    local candidates = {}
    nearbyCartridges.spec = ensureSpec(handTool)
    nearbyCartridges.candidates = candidates
    overlapSphere(px, py, pz, radius, "onOverlap", nearbyCartridges,
        CollisionFlag.DYNAMIC_OBJECT + CollisionFlag.VEHICLE, true, true, true)
    nearbyCartridges.candidates, nearbyCartridges.spec = nil, nil

    local visible = {}
    for cartridge in pairs(candidates) do
        local x, y, z = getWorldTranslation(cartridge.rootNode)
        if cartridge ~= aimed and (x - px)^2 + (y - py)^2 + (z - pz)^2 < radius^2 then
            -- Probe just above the pallet origin so a floor contact does not obscure it.
            local dx, dy, dz = x - cx, y + 0.03 - cy, z - cz
            local distance = math.sqrt(dx^2 + dy^2 + dz^2)
            local hit, hitDistance
            if distance > 0.01 then
                hit, hitDistance = getCartridgeRayHit(cx, cy, cz, dx / distance, dy / distance, dz / distance, distance)
            end
            if hitDistance == nil or hitDistance >= distance or hit == cartridge then
                visible[#visible + 1] = cartridge
            end
        end
    end
    return visible
end

local function getCartridgeTier(cartridge)
    local grams, _, tier = getItemGrease(cartridge)
    return tier, grams
end

--- The gun is already full of the cartridge's grease: a reload would only
--- throw grease away.
local function isGunFullOf(handTool, cartridge)
    if ensureSpec(handTool).toolKind == "chainOilBottle" then
        local amount, capacity = getItemGrease(cartridge, true)
        return capacity > 0 and amount >= capacity - 0.001
    end
    local grams, capacity, tier = M.getGunGrease(handTool)
    if M.isLeverOiler(handTool) then return capacity > 0 and grams >= capacity - 0.001 end
    return tier ~= nil and capacity > 0 and grams >= capacity - 0.5 and tier == getCartridgeTier(cartridge)
end

-- Keep an inaccessible item selectable so its marker can explain the refusal.
-- The bottle can be the held item or the target of the refill.
local function getOilRefillAccessBlockKey(handTool, target)
    local access = g_currentMission ~= nil and g_currentMission.accessHandler or nil
    if access == nil or access.canPlayerAccess == nil then return nil end
    local player = handTool:getCarryingPlayer()
    local held = getGunItem(handTool)
    if player == nil or held == nil then return nil end
    local bottle, oiler = target, held
    if ensureSpec(handTool).toolKind == "chainOilBottle" then bottle, oiler = held, target end
    if not access:canPlayerAccess(bottle, player) then return "ads_oiler_no_bottle_access" end
    if not access:canPlayerAccess(oiler, player) then return "ads_oiler_no_oiler_access" end
end

local function getReloadBlockKey(handTool, cartridge, spec)
    if spec.isOilRefill then
        local reason = getOilRefillAccessBlockKey(handTool, cartridge)
        if reason ~= nil then return reason end
    end
    if isGunFullOf(handTool, cartridge) then
        return spec.isOilRefill and "ads_oiler_full" or "ads_grease_gun_full"
    end
end

-- Grease type name of a cartridge slot (ads_grease_type_lizard, ...).
local function getTierName(tier)
    return g_i18n:getText("ads_grease_type_" .. string.lower(tier or "original"))
end

local onGreaseStroke
local onGreaseReload

-- A bottle can supply several top-ups. Keep any unaccepted volume in
-- its original bottle, including the last fraction of a pump stroke.
local function fillOiler(item, source, heldBottle)
    local available, _, _, oil = getItemGrease(source, true)
    local amount, capacity = getItemGrease(item, true)
    if oil == nil or available <= 0 or capacity - amount <= 0.001
        or (amount == 0 and item:getFillUnitFillLevel(1) > 0) then return false end
    local farmId = source:getOwnerFarmId()
    local taken = -source:addFillUnitFillLevel(farmId, 1, -math.min(available, capacity - amount), oil, ToolType.UNDEFINED, nil)
    if taken <= 0 then return false end
    local accepted = item:addFillUnitFillLevel(item:getOwnerFarmId(), 1, taken, oil, ToolType.UNDEFINED, nil)
    if accepted < taken then
        source:addFillUnitFillLevel(farmId, 1, taken - accepted, oil, ToolType.UNDEFINED, nil)
    end
    if accepted <= 0 then return false end
    ADS_ServiceMaterial.transferCost(source, item, accepted, available)
    if source:getFillUnitFillLevel(1) <= 0.0001 and not source.markedForDeletion then
        if heldBottle ~= nil then
            -- End the grip and clear its parked item together.
            ADS_Canisters.destroyServer(heldBottle:getCarryingPlayer(), heldBottle)
        else
            source:delete()
        end
    end
    return true
end

--- Server: the world target is a cartridge, a bottle, or the oiler itself.
--- Only a cartridge swap discards the grease left in the gun.
function M:reloadGreaseServer(cartridge, connection)
    if not self.isServer then
        return false
    end

    local spec = ensureSpec(self)
    local player = getRequestingPlayer(self, connection)
    local item = getGunItem(self)
    local heldBottle = spec.toolKind == "chainOilBottle"
    if (spec.toolKind ~= "greaseGun" and not heldBottle) or spec.serverGreaseUse ~= nil
        or player == nil or item == nil or not isReloadTarget(cartridge, spec) then
        return false
    end

    if spec.isOilRefill then
        local grip = self[ADS_Canisters.HAND_TOOL_SPEC_NAME]
        if (self.getIsHeld ~= nil and not self:getIsHeld()) or (grip ~= nil and grip.isReleased)
            or (player.getIsInVehicle ~= nil and player:getIsInVehicle()) or item.markedForDeletion
            or (heldBottle and not ADS_Canisters.isChainOilBottle(item))
            or (spec.isLeverOiler and not ADS_Canisters.isLeverOilerItem(item))
            or ADS_Canisters.getHeldByPlayer(cartridge) ~= nil then return false end
    end

    local px, py, pz = getPlayerWorldPosition(player)
    local cx, cy, cz = getWorldTranslation(cartridge.rootNode)
    local reach = getGreaseSetting("GREASE_CARTRIDGE_REACH", 2.5) + 1.5
    if px == nil or MathUtil.vector3Length(cx - px, cy - py, cz - pz) > reach then
        return false
    end

    if spec.isOilRefill then
        local reason = getOilRefillAccessBlockKey(self, cartridge)
        if reason ~= nil then return false, reason end
    else
        local access = g_currentMission ~= nil and g_currentMission.accessHandler or nil
        if access ~= nil and access.canPlayerAccess ~= nil and not access:canPlayerAccess(cartridge, player) then
            return false
        end
    end

    if heldBottle then
        -- Both fill units replicate natively. Never send a stroke or gun
        -- counter for a bottle that may already be going out of the hand.
        return fillOiler(cartridge, item, self)
    end
    if spec.isLeverOiler then
        if not fillOiler(item, cartridge) then return false end
        spec.greaseReloadCount = ((spec.greaseReloadCount or 0) + 1) % 256
        refreshGunStreamState(self)
        if self.isClient then onGreaseReload(self) end
        return true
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

local function getGreaseUseTarget(handTool, targetVehicle, key, connection)
    local spec = ensureSpec(handTool)
    local player = getRequestingPlayer(handTool, connection)
    if spec.toolKind ~= "greaseGun" or player == nil
        or (key == "implementChainLubrication") ~= (spec.isLeverOiler == true)
        or (handTool.getIsHeld ~= nil and not handTool:getIsHeld())
        or (player.getIsInVehicle ~= nil and player:getIsInVehicle()) then
        return nil
    end

    local vehicle = targetVehicle
    if vehicle == nil or vehicle.isDeleted or (vehicle.spec_AdvancedDamageSystem == nil
        and vehicle.spec_AdvancedDamageSystemImplement == nil) then
        return nil
    end

    if (ADS_UsedVehicles ~= nil and ADS_UsedVehicles.isVehicleForSale(vehicle))
        or isContractWorkLocked(vehicle) then
        return nil
    end

    if not canUseServiceTools(vehicle, player)
        or (vehicle.spec_AdvancedDamageSystemImplement ~= nil and not ADS_ServicePoints.canAccess(vehicle, player)) then
        return nil
    end

    -- One named lubrication point; its position comes from the server's own geometry.
    local px, py, pz = getPlayerWorldPosition(player)
    if not isGreaseVehicleInReach(vehicle, player) or px == nil
        or not ADS_ServicePoints.isLubricationPointWithinReach(vehicle, key, px, py, pz,
            getGreaseSetting("GREASE_POINT_SERVER_TOLERANCE", 1.0)) then
        return nil
    end

    if spec.isLeverOiler and ADS_ImplementState.isChainDriveActive(vehicle) then
        return nil, "oilerDriveActive"
    end
    local keys = { key }
    local gunGrams, _, tier, fillTypeIndex, isLimited = M.getGunGrease(handTool)
    if tier == nil or gunGrams <= 0 then
        return nil
    end
    if not ADS_Consumables.canAcceptGrease(vehicle, keys, tier) then
        return nil
    end
    return vehicle, keys, gunGrams, tier, fillTypeIndex, isLimited
end

--- Grams one gun stroke pumps into a point that holds pointGrams when full.
--- Small points take GREASE_STROKE_GRAMS strokes; above REFERENCE_GRAMS the
--- strokes to fill an empty point grow only as (grams / reference) ^ EXPONENT,
--- capped at MAX_STROKES, so a big combine is not greased for minutes.
function M.getGreaseStrokeGrams(pointGrams)
    local baseGrams = math.max(getGreaseSetting("GREASE_STROKE_GRAMS", 8), 0)
    local grams = tonumber(pointGrams)
    local scaling = ADS_Config ~= nil and ADS_Config.HAND_TOOLS ~= nil
        and ADS_Config.HAND_TOOLS.GREASE_STROKE_SCALING or nil
    if grams == nil or scaling == nil or baseGrams <= 0 then
        return baseGrams
    end
    local referenceGrams = math.max(tonumber(scaling.REFERENCE_GRAMS) or 24, baseGrams)
    if grams <= referenceGrams then
        return baseGrams
    end
    local exponent = math.max(tonumber(scaling.EXPONENT) or 0.6, 0)
    local maxStrokes = math.max(math.floor(tonumber(scaling.MAX_STROKES) or 15), 1)
    local referenceStrokes = math.ceil(referenceGrams / baseGrams - 1e-6)
    local strokes = math.ceil(referenceStrokes * (grams / referenceGrams) ^ exponent - 1e-6)
    strokes = math.min(math.max(strokes, 1), maxStrokes)
    return math.max(grams / strokes, baseGrams)
end

--- Server: one confirmed pump stroke; all start/tick paths share validation.
function M:applyGreaseServer(targetVehicle, key, connection)
    if not self.isServer then return false end
    local vehicle, keys, available, tier, fillTypeIndex, isLimited = getGreaseUseTarget(self, targetVehicle, key, connection)
    if vehicle == nil then return false, keys end -- On refusal the second result is the reason.
    local spec = ensureSpec(self)

    local usedAmount, level
    local materialCost = 0
    if spec.isLeverOiler then
        local item = getGunItem(self)
        local farm = item:getOwnerFarmId()
        local dose = math.min(ADS_Config.HAND_TOOLS.LEVER_OILER_HAND.STROKE_ML, available)
        local taken = -item:addFillUnitFillLevel(farm, 1, -dose, fillTypeIndex, ToolType.UNDEFINED, nil)
        if taken <= 0 then return false end
        usedAmount, level = ADS_Consumables.addChainOil(vehicle, taken)
        if usedAmount < taken then
            item:addFillUnitFillLevel(farm, 1, taken - usedAmount, fillTypeIndex, ToolType.UNDEFINED, nil)
        end
        if usedAmount > 0 then
            materialCost = ADS_ServiceMaterial.consumeCost(item, usedAmount, available)
        end
        refreshGunStreamState(self)
    else
        local pointGrams = ADS_Consumables.getLubricationPointGrams ~= nil
            and ADS_Consumables.getLubricationPointGrams(vehicle, key) or nil
        local strokeGrams = math.min(M.getGreaseStrokeGrams(pointGrams), available)
        usedAmount, level = ADS_Consumables.addGrease(vehicle, keys, strokeGrams, tier)
    end
    if usedAmount <= 0 then
        return false
    end

    if isLimited and not spec.isLeverOiler then
        local item = getGunItem(self)
        item:addFillUnitFillLevel(item:getOwnerFarmId(), GREASE_FILL_UNIT, -usedAmount, fillTypeIndex,
            ToolType.UNDEFINED, nil)
        refreshGunStreamState(self)
    end

    spec.greaseLevel = level
    spec.greaseStrokeCount = ((spec.greaseStrokeCount or 0) + 1) % 256
    if ADS_Maintenance ~= nil and ADS_Maintenance.recordManualService ~= nil then
        for _, pointKey in ipairs(keys) do
            ADS_Maintenance.recordManualService(vehicle,
                ADS_Maintenance.PROCEDURE_TYPES.LUBRICATE, pointKey, tier, materialCost)
        end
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
--                     GREASE USE SESSION
-- ----------------------------------------------------------

local function clearGreaseConnectActivity(use)
    if use ~= nil and use.activityShown then
        if ADS_Hud ~= nil and ADS_Hud.clearHandActivity ~= nil then ADS_Hud.clearHandActivity() end
        use.activityShown = nil
    end
end

function M:applyGreaseUseState(connected, vehicle, elapsed)
    if not self.isClient then return end
    local spec = ensureSpec(self)
    local use = spec.greaseUse
    if connected then
        if use ~= nil and use.phase ~= "detaching" then return end
        local time = elapsed or 0
        local attaching = time < ADS_Config.HAND_TOOLS.GREASE_USE.CONNECT_MS
        spec.greaseUse = { phase = attaching and "attaching" or "attached", elapsed = time, vehicle = vehicle,
            poseFrom = spec.greaseAnimation ~= nil and spec.greaseAnimation.useWeight or 0 }
        if attaching and ADS_Audio ~= nil and not spec.isLeverOiler then ADS_Audio.play(self, "tool.greaseGun.connect") end
    elseif use ~= nil and use.phase ~= "detaching" then
        clearGreaseConnectActivity(use)
        local cfg = ADS_Config.HAND_TOOLS.GREASE_USE
        use.releaseFrom = math.min(use.elapsed / cfg.CONNECT_MS, 1)
        use.poseReleaseFrom = spec.greaseAnimation ~= nil and spec.greaseAnimation.useWeight or 0
        use.phase, use.elapsed = "detaching", 0
        if ADS_Audio ~= nil then
            ADS_Audio.stop(self, "tool.greaseGun.connect")
            if not spec.isLeverOiler then ADS_Audio.play(self, "tool.greaseGun.disconnect") end
        end
    end
    self:raiseActive()
end

local function publishGreaseUse(handTool, connected, vehicle, refusal)
    if handTool.isClient then M.applyGreaseUseState(handTool, connected, vehicle) end
    if g_server ~= nil then
        g_server:broadcastEvent(ADS_HandToolSyncEvent.new(handTool,
            connected and "greaseAttach" or refusal or "greaseDetach", vehicle), nil, nil, handTool)
    end
end

local function endGreaseUseServer(handTool, refusal)
    ensureSpec(handTool).serverGreaseUse = nil
    publishGreaseUse(handTool, false, nil, refusal)
end

function M:setGreaseGunActiveServer(active, vehicle, key, connection)
    if not self.isServer then return false end
    local spec = ensureSpec(self)
    if spec.toolKind ~= "greaseGun" or (connection ~= nil and getRequestingPlayer(self, connection) == nil) then
        return false
    end
    if not active then
        if spec.serverGreaseUse ~= nil then
            endGreaseUseServer(self)
        end
        return true
    end
    if spec.serverGreaseUse ~= nil then return false end
    local target, keysOrReason = getGreaseUseTarget(self, vehicle, key, connection)
    if target == nil then
        endGreaseUseServer(self, keysOrReason)
        return false
    end
    local cfg = ADS_Config.HAND_TOOLS.GREASE_USE
    spec.serverGreaseUse = { vehicle = vehicle, key = key, player = getRequestingPlayer(self, connection), elapsed = 0,
        nextStroke = cfg.CONNECT_MS, validateElapsed = 0 }
    publishGreaseUse(self, true, vehicle)
    self:raiseActive()
    return true
end

local function updateGreaseUseServer(handTool, dt)
    local use = ensureSpec(handTool).serverGreaseUse
    if use == nil then return end
    handTool:raiseActive()
    local cfg = ADS_Config.HAND_TOOLS.GREASE_USE
    use.elapsed = use.elapsed + math.max(dt or 0, 0)
    use.validateElapsed = use.validateElapsed + math.max(dt or 0, 0)
    if use.validateElapsed >= cfg.VALIDATE_MS then
        use.validateElapsed = use.validateElapsed % cfg.VALIDATE_MS
        if getRequestingPlayer(handTool, nil) ~= use.player then
            endGreaseUseServer(handTool)
            return
        end
        local target, keysOrReason = getGreaseUseTarget(handTool, use.vehicle, use.key, nil)
        if target == nil then
            endGreaseUseServer(handTool, keysOrReason)
            return
        end
    end
    while use.elapsed >= use.nextStroke do
        local applied, refusal = M.applyGreaseServer(handTool, use.vehicle, use.key, nil)
        if not applied then
            endGreaseUseServer(handTool, refusal)
            return
        end
        use.nextStroke = use.nextStroke + cfg.STROKE_INTERVAL_MS
    end
end

-- ----------------------------------------------------------
--                   GREASE GUN: CLIENT SIDE
-- ----------------------------------------------------------

-- Keep the owner's bar alive while pumping and briefly after a stroke.
local GREASE_DISPLAY_MS = 100
-- How often a running reload checks that the cartridge is still in view.
local RELOAD_TARGET_CHECK_MS = 200

local function isLocalOwner(handTool)
    return g_localPlayer ~= nil and handTool.getCarryingPlayer ~= nil
        and handTool:getCarryingPlayer() == g_localPlayer
end

local function showGreaseBlockReason(reason, vehicle)
    local reasons = ADS_Consumables.GREASE_BLOCK_REASONS
    if reason == reasons.FOR_SALE then
        showToolNotice(g_i18n:getText("ads_ws_error_vehicleForSale"))
    elseif reason == reasons.CONTRACT_LOCKED then
        showToolNotice(ADS_RepairContracts.getWorkLockText())
    elseif reason == reasons.NO_VEHICLE then
        showToolNotice(g_i18n:getText("ads_grease_gun_no_vehicle"))
    elseif reason == reasons.NOT_REQUIRED then
        showToolNotice(string.format(g_i18n:getText("ads_grease_gun_lubrication_not_require"), getVehicleName(vehicle)))
    end
end

--- Each confirmed stroke plays the pump sound on all clients and
--- updates the owner's activity bar. The point HUD shows when it is full.
onGreaseStroke = function(handTool, strokeCount)
    local spec = ensureSpec(handTool)
    if spec.greaseUse ~= nil and spec.greaseUse.phase == "attaching" then
        spec.greaseUse.phase = "attached"
        spec.greaseUse.elapsed = ADS_Config.HAND_TOOLS.GREASE_USE.CONNECT_MS
    end
    startGreaseGunAnimation(handTool, strokeCount)
    if ADS_Audio ~= nil and spec.samples ~= nil and spec.samples.greaseGun ~= nil then
        ADS_Audio.play(handTool, "tool.greaseGun")
    end

    if not isLocalOwner(handTool) or spec.greasePointName == nil then
        return
    end

    spec.greaseLevelBeforeStroke = spec.greaseLastShownLevel
    spec.greaseLastShownLevel = spec.greaseLevel
    spec.greaseDisplayUntil = (g_time or 0) + GREASE_DISPLAY_MS
end

local function formatRoundedGreaseAmount(amount, kind)
    if ADS_Units.isMetric() then return tostring(math.floor(amount + 0.5)) end
    return ADS_Units.number(amount, kind, 0)
end

--- Owner client, once per reload the server confirmed.
onGreaseReload = function(handTool)
    if not isLocalOwner(handTool) then
        return
    end
    local grams, _, tier = M.getGunGrease(handTool)
    if M.isLeverOiler(handTool) then
        showToolNotice(string.format(g_i18n:getText("ads_oiler_reloaded"),
            formatRoundedGreaseAmount(grams, "ml"), ADS_Units.label("ml", g_i18n:getText("ads_unit_ml_short"))), "info")
    else
        showToolNotice(string.format(g_i18n:getText("ads_grease_gun_reloaded"), getTierName(tier),
            formatRoundedGreaseAmount(grams, "g"), ADS_Units.label("g", g_i18n:getText("ads_unit_gram_short"))), "info")
    end
end

-- Reload transforms and the hidden source cartridge are local presentation.
-- Source collisions still support the aim check; only the server moves fill.
local activeReload = nil

local function poseReloadPart(part, x, y, z, turnY, turnZ)
    setTranslation(part.node, part.x + x, part.y + y, part.z + z)
    setRotation(part.node, part.rx, part.ry + turnY, part.rz + turnZ)
end

local function reloadPhase(progress, from, to)
    local t = math.max(0, math.min((progress - from) / (to - from), 1))
    return t * t * (3 - 2 * t)
end

-- Owner presentation. Keep the world bottle's collision in place for
-- periodic aim checks. Rotate the copy about its mouth over the open neck.
local function poseOilerRefill(reload, progress, dt)
    local a = reload.animation
    local open = reloadPhase(progress, 0.02, 0.24) * (1 - reloadPhase(progress, 0.76, 0.98))
    local present = reloadPhase(progress, 0, 0.22) * (1 - reloadPhase(progress, 0.78, 1))
    setTranslation(a.node, a.x, a.y - 0.055 * present, a.z + 0.04 * present)
    setTranslation(a.head, 0, 0.06 * open, 0.14 * open * open)
    setRotation(a.head, 0, math.rad(65) * open, 0)
    local bottle = reload.bottle
    if bottle == nil then return end
    local approach = reloadPhase(progress, 0.19, 0.39) * (1 - reloadPhase(progress, 0.61, 0.81))
    local tilt = reloadPhase(progress, 0.27, 0.46) * (1 - reloadPhase(progress, 0.54, 0.73))
    local angle = math.rad(20 + 114 * tilt)
    local y = 0.112 + 0.045 * (1 - tilt)
    setRotation(bottle, angle, 0, 0)
    setTranslation(bottle, 0.024, y - 0.1905 * math.cos(angle), -0.46 * (1 - approach) - 0.1905 * math.sin(angle))
    setVisibility(bottle, approach > 0)
    if reload.stream ~= nil then
        local flowing = approach >= 0.999 and angle > math.rad(96)
        if flowing or reload.stream.activeKey ~= nil then
            -- Point the short stream into the neck as the bottle turns.
            setRotation(reload.stream.spout, math.pi * 0.5 - angle, 0, 0)
            adsCanisterHandTool.updatePourStream(reload.stream, flowing, "motorOil", 0.003, 1, dt, false, 0, y - 0.094)
        end
    end
end

local function poseReload(reload, progress, dt)
    local animation = reload.animation
    if animation == nil then return end
    if reload.isOiler then return poseOilerRefill(reload, progress, dt) end
    local cfg = ADS_Config.HAND_TOOLS.GREASE_RELOAD_ANIMATION
    local present = reloadPhase(progress, 0, 0.12) * (1 - reloadPhase(progress, 0.88, 1))
    local withdraw = reloadPhase(progress, 0.03, 0.16) * (1 - reloadPhase(progress, 0.85, 0.94))
    local open = reloadPhase(progress, 0.16, 0.32) * (1 - reloadPhase(progress, 0.67, 0.85))
    local turn = reloadPhase(progress, 0.12, 0.22) * (1 - reloadPhase(progress, 0.78, 0.88))
    local offset = cfg.CYLINDER_OFFSET
    local x, y, z = offset[1] * open, offset[2] * open, offset[3] * open
    local twist = math.rad(cfg.UNSCREW_DEGREES) * turn
    setRotation(animation.node, animation.rx + math.rad(cfg.TILT_DEGREES) * present,
        animation.ry, animation.rz + math.rad(cfg.ROLL_DEGREES) * present)
    -- Raise and extend the gun so the open mouth remains inside the camera
    -- view while the long cartridge is lowered into it.
    setTranslation(animation.node, animation.x, animation.y + cfg.LIFT_METERS * present,
        animation.z - cfg.FORWARD_METERS * present)
    poseReloadPart(animation.reloadCylinder, x, y, z, twist, 0)
    poseReloadPart(animation.follower, x, y - cfg.ROD_PULL_METERS * withdraw, z, twist, 0)
    -- Swing the lever outward before the barrel moves across its rest path.
    poseAnimatedPart(animation.lever, math.rad(cfg.LEVER_OPEN_DEGREES) * present)

    -- The cartridge first aligns above the open mouth, then slides down the
    -- barrel axis. Its lower end clears the lip before insertion begins.
    local align = reloadPhase(progress, 0.32, 0.44)
    local insert = reloadPhase(progress, 0.44, 0.67)
    -- Compensate for the barrel's half-turn: approach stays on the same side.
    poseReloadPart(animation.reloadCartridge, -cfg.CARTRIDGE_APPROACH_METERS * (1 - align),
        cfg.CARTRIDGE_CLEARANCE_METERS * (1 - insert), 0, 0, math.rad(20) * (1 - align))
    setVisibility(animation.reloadCartridge.node, progress >= 0.32 and progress < 0.68)
end

local function resetReloadPose(reload)
    if reload == nil or reload.animation == nil then return end
    local animation = reload.animation
    if reload.isOiler then
        if reload.heldVisual ~= nil then
            if entityExists(reload.heldVisual) then setVisibility(reload.heldVisual, reload.heldWasVisible) end
        elseif entityExists(animation.head) then
            setTranslation(animation.head, 0, 0, 0)
            setRotation(animation.head, 0, 0, 0)
            setGreaseGunPose(animation, 0, 0)
        end
        if reload.stream ~= nil then
            adsCanisterHandTool.deletePourStream(reload.stream)
            reload.stream = nil
        end
        if reload.bottle ~= nil and entityExists(reload.bottle) then delete(reload.bottle) end
        reload.bottle = nil
        if reload.heldVisual ~= nil then
            if entityExists(animation.node) then delete(animation.node) end
            reload.animation = nil
        end
        return
    end
    setGreaseGunPose(animation, 0, 0)
    poseReloadPart(animation.reloadCylinder, 0, 0, 0, 0, 0)
    poseReloadPart(animation.follower, 0, 0, 0, 0, 0)
    poseReloadPart(animation.reloadCartridge, 0, 0, 0, 0, 0)
    setVisibility(animation.reloadCartridge.node, false)
end

local function showReloadSource(reload, show)
    local source = reload.cartridge
    if source.isDeleted then return end
    if show then
        if reload.sourceIsBox then
            ADS_GreaseBox.setReloadPreview(source, false)
        elseif reload.sourceVisual ~= nil then
            setVisibility(reload.sourceVisual, reload.sourceWasVisible)
        end
    elseif ADS_GreaseBox ~= nil and ADS_GreaseBox.setReloadPreview ~= nil
        and ADS_GreaseBox.setReloadPreview(source, true) then
        reload.sourceIsBox = true
    else
        local node = resolveMappedNode(source, "visual")
        if node ~= nil and node ~= 0 then
            reload.sourceVisual, reload.sourceWasVisible = node, getVisibility(node)
            setVisibility(node, false)
        end
    end
end

local function clearReload()
    local reload = activeReload
    if reload == nil then return end
    resetReloadPose(reload)
    showReloadSource(reload, true)
    ensureSpec(reload.handTool).actionHintTimer = 0
    activeReload = nil
end

--- Owner-only reply to the existing completed reload request. Keep the
--- source hidden until its fill/delete update arrives, avoiding a brief pop-in.
function M:applyGreaseReloadResult(accepted, reason)
    local reload = activeReload
    if reload == nil or reload.handTool ~= self or not reload.awaitingServer then return end
    if not accepted then
        clearReload()
        if reason ~= nil then showToolNotice(g_i18n:getText(reason)) end
        return
    end
    reload.accepted = true
    self:raiseActive()
end

local function cancelReload(handTool, showMessage)
    if activeReload == nil or (handTool ~= nil and activeReload.handTool ~= handTool) then
        return
    end
    -- The empty bottle may leave the hand before the reply or the next
    -- client frame. A completed request is no longer a local cancellation.
    showMessage = showMessage and not activeReload.awaitingServer
    clearReload()
    if ADS_Audio ~= nil and handTool ~= nil then
        ADS_Audio.stop(handTool, "tool.greaseGun.reload")
    end
    if showMessage then
        showToolNotice(g_i18n:getText(ensureSpec(handTool).isOilRefill and "ads_oiler_cancelled" or "ads_grease_gun_reload_cancelled"), "stopped")
    end
end

-- The carry specialization may delete the cloned mesh before onDelete
-- here. Release shared stream resources while its parent is still valid.
function M.unbindOilerVisual(handTool)
    local spec = handTool[SPEC_NAME]
    local animation = spec and spec.greaseAnimation
    cancelReload(handTool, false)
    if animation == nil or animation.head == nil then return end
    if animation.stream ~= nil then adsCanisterHandTool.deletePourStream(animation.stream) end
    spec.greaseAnimation = nil
end

-- With the bottle in hand, temporarily mount the aimed oiler in the
-- same grip used by the normal refill. Neither physical item moves.
local function mountRefillOiler(reload)
    local tool = reload.handTool
    local grip = resolveMappedNode(tool, "carryGrip")
    if grip == nil or grip == 0 or tool.adsCarryVisual == nil then return end
    local visual = clone(reload.sourceVisual, false, false, false)
    if visual == nil or visual == 0 then return end
    local pivot = createTransformGroup("oilerRefill")
    link(grip, pivot)
    link(pivot, visual)
    local pose = ADS_Config.HAND_TOOLS.LEVER_OILER_HAND
    setTranslation(visual, unpack(pose.OFFSET))
    setRotation(visual, math.rad(pose.ROTATION[1]), math.rad(pose.ROTATION[2]), math.rad(pose.ROTATION[3]))
    setVisibility(visual, true)
    reload.heldVisual = tool.adsCarryVisual
    reload.heldWasVisible = getVisibility(reload.heldVisual)
    setVisibility(reload.heldVisual, false)
    reload.animation = {node = pivot, x = 0, y = 0, z = 0, visual = visual, head = getChild(visual, "pumpHead")}
end

local function startReload(handTool, cartridge)
    if activeReload ~= nil then cancelReload(activeReload.handTool, false) end
    resetGreaseGunAnimation(handTool)
    local spec = ensureSpec(handTool)
    local animation = spec.greaseAnimation
    local oil = spec.isOilRefill
    spec.greaseReloadPoint = nil
    spec.nearbyGreaseCartridges = nil
    spec.actionHintText, spec.actionNoticeText = nil, nil
    -- Old models remain usable without the new cosmetic nodes.
    if animation ~= nil and not spec.isLeverOiler and (animation.reloadCylinder == nil or animation.reloadCartridge == nil
        or animation.follower == nil) then
        animation = nil
    end
    activeReload = {
        handTool = handTool,
        cartridge = cartridge,
        isOiler = oil,
        title = oil and g_i18n:getText("ads_oiler_refilling")
            or string.format(g_i18n:getText("ads_grease_gun_reload_in_progress"), getTierName(getCartridgeTier(cartridge))),
        elapsed = 0,
        duration = math.max(getGreaseSetting("GREASE_RELOAD_DURATION_MS", 4000), 0),
        checkTimer = RELOAD_TARGET_CHECK_MS,
        animation = animation,
        sourceGrams = cartridge:getFillUnitFillLevel(GREASE_FILL_UNIT) or 0
    }
    showReloadSource(activeReload, false)
    local bottleVisual = activeReload.sourceVisual
    if spec.toolKind == "chainOilBottle" and activeReload.sourceVisual ~= nil then
        mountRefillOiler(activeReload)
        animation = activeReload.animation
        bottleVisual = resolveMappedNode(getGunItem(handTool), "visual")
    end
    if animation ~= nil and oil then
        if bottleVisual ~= nil and bottleVisual ~= 0 then
            local copy = clone(bottleVisual, false, false, false)
            if copy ~= nil and copy ~= 0 then
                link(animation.visual, copy)
                setVisibility(getChild(copy, "cap"), false)
                activeReload.bottle = copy
                if adsCanisterHandTool ~= nil and adsCanisterHandTool.createPourStream ~= nil then
                    activeReload.stream = adsCanisterHandTool.createPourStream(getChild(copy, "pourOrigin"))
                end
            end
        end
        poseReload(activeReload, 0)
    elseif animation ~= nil then
        local tierIndex = GREASE_TIER_INDEX[getCartridgeTier(cartridge)] or 2
        for i = 1, 3 do
            local node = animation.reloadLabels[i]
            if node ~= nil and node ~= 0 then setVisibility(node, i == tierIndex) end
        end
        poseReload(activeReload, 0)
    end
    -- 4 s cartridge change, the same length as GREASE_RELOAD_DURATION_MS
    if ADS_Audio ~= nil then
        ADS_Audio.play(handTool, "tool.greaseGun.reload")
    end
    handTool:raiseActive()
end

local function getReloadProgress(reload)
    return reload.duration > 0 and math.min(reload.elapsed / reload.duration, 1) or 1
end

local function updateReloadClient(handTool, dt)
    local reload = activeReload
    if reload == nil or reload.handTool ~= handTool then
        return
    end

    if handTool.isDeleted or not handTool:getIsHeld() or reload.cartridge.isDeleted then
        -- Deletion after sending the request is the normal single-cartridge
        -- result, not a player cancellation.
        cancelReload(handTool, not reload.awaitingServer)
        return
    end

    if reload.awaitingServer then
        if reload.accepted and (reload.isOiler
            or (reload.cartridge:getFillUnitFillLevel(GREASE_FILL_UNIT) or 0) < reload.sourceGrams - 0.5) then
            clearReload()
        else
            handTool:raiseActive()
        end
        return
    end

    reload.checkTimer = reload.checkTimer - dt
    if reload.checkTimer <= 0 then
        reload.checkTimer = RELOAD_TARGET_CHECK_MS
        if findCartridgeTarget(handTool) ~= reload.cartridge then
            cancelReload(handTool, true)
            return
        end
        local reason = reload.isOiler and getOilRefillAccessBlockKey(handTool, reload.cartridge) or nil
        if reason ~= nil then
            cancelReload(handTool, false)
            showToolNotice(g_i18n:getText(reason))
            return
        end
    end

    reload.elapsed = reload.elapsed + math.max(dt or 0, 0)
    local progress = getReloadProgress(reload)
    -- Only the active reload's smooth transforms run each frame; reach and
    -- target validation retain their existing periodic check above.
    poseReload(reload, progress, dt)
    if progress < 1 then
        handTool:raiseActive()
        return
    end

    local cartridge = reload.cartridge
    resetReloadPose(reload)
    reload.awaitingServer = true
    if handTool.isServer then
        local accepted, reason = handTool:reloadGreaseServer(cartridge, nil)
        -- Host fill changes are synchronous, including a refused request.
        clearReload()
        if not accepted and reason ~= nil then showToolNotice(g_i18n:getText(reason)) end
    else
        ADS_HandToolSyncEvent.send(handTool, "reload", cartridge)
        handTool:raiseActive()
    end
end

--- Owner client: why the vehicle under the crosshair offers no lubrication
--- point to grease (the HUD hides points of vehicles that are not serviceable).
local function getGreaseNoPointReason(vehicle)
    local reasons = ADS_Consumables.GREASE_BLOCK_REASONS
    vehicle = normalizeConnectedVehicle(vehicle)
    if vehicle == nil or vehicle.isDeleted or (vehicle.spec_AdvancedDamageSystem == nil
        and vehicle.spec_AdvancedDamageSystemImplement == nil) then
        return reasons.NO_VEHICLE, nil
    end
    if ADS_UsedVehicles ~= nil and ADS_UsedVehicles.isVehicleForSale(vehicle) then
        return reasons.FOR_SALE, vehicle
    end
    if isContractWorkLocked(vehicle) then
        return reasons.CONTRACT_LOCKED, vehicle
    end
    if vehicle.spec_AdvancedDamageSystemImplement ~= nil then
        for _, key in ipairs(ADS_ServicePoints.LUBRICATION_POINT_KEYS) do
            if ADS_ServicePoints.getLubricationPointOffset(vehicle, key) ~= nil then return nil, vehicle end
        end
        return reasons.NOT_REQUIRED, vehicle
    end
    if AdvancedDamageSystem.getVehicleCapability(vehicle, "requiresLubrication") ~= true then
        return reasons.NOT_REQUIRED, vehicle
    end
    -- The points are visible on the vehicle; aiming at one is the answer.
    return nil, vehicle
end

local function isAimedGreasePoint(handTool, use)
    if ADS_ServicePointHud == nil or ADS_ServicePointHud.getGreaseTarget == nil then return false end
    local vehicle, key = ADS_ServicePointHud.getGreaseTarget(handTool)
    return vehicle ~= nil and vehicle == use.vehicle and key == use.key
end

--- Owner client, on press: reload from a cartridge or begin a held-use session.
local function requestGreaseUse(handTool)
    local spec = ensureSpec(handTool)
    if spec.greaseUse ~= nil then return end

    -- A click during a reload stops it.
    if activeReload ~= nil and activeReload.handTool == handTool then
        if not activeReload.awaitingServer then cancelReload(handTool, true) end
        return
    end

    local cartridge = findCartridgeTarget(handTool)
    if cartridge ~= nil then
        local reason = getReloadBlockKey(handTool, cartridge, spec)
        if reason ~= nil then
            showToolNotice(g_i18n:getText(reason))
        else
            startReload(handTool, cartridge)
        end
        return
    end

    if spec.toolKind == "chainOilBottle" then return end

    local grams, _, tier = M.getGunGrease(handTool)
    local target, key = nil, nil
    if ADS_ServicePointHud ~= nil and ADS_ServicePointHud.getGreaseTarget ~= nil then
        target, key = ADS_ServicePointHud.getGreaseTarget(handTool)
    end
    if target == nil then
        -- No point under the crosshair: explain only why a vehicle shows no points.
        local reason, vehicle = getGreaseNoPointReason(getRaycastVehicle(handTool, getRaycastDistance()))
        if reason ~= nil then showGreaseBlockReason(reason, vehicle) end
        return
    end
    local keys = { key }
    -- The point HUD explains a running chain drive or a full point.
    if (spec.isLeverOiler and ADS_ImplementState.isChainDriveActive(target))
        or not ADS_Consumables.canAcceptGrease(target, keys, tier) then
        if ADS_ServicePointHud.playDenied ~= nil then ADS_ServicePointHud.playDenied() end
        return
    end

    if tier == nil or grams <= 0 then
        showToolNotice(g_i18n:getText(spec.isLeverOiler and "ads_oiler_empty" or "ads_grease_gun_empty"))
        return
    end

    spec.greasePointName = ADS_Consumables.getLubricationPointsName(keys, target)
    spec.greaseTargetVehicle = target
    spec.greaseKeys = keys
    -- The HUD draws this stroke's grease from here to the new level.
    spec.greaseLevelBeforeStroke = ADS_Consumables.getLubricationLevel(target, keys)
    spec.greaseLastShownLevel = spec.greaseLevelBeforeStroke
    M.applyGreaseUseState(handTool, true, target)
    if spec.greaseUse ~= nil then spec.greaseUse.key, spec.greaseUse.targetLostMs = key, 0 end
    if handTool.isServer then
        M.setGreaseGunActiveServer(handTool, true, target, key, nil)
    else
        ADS_HandToolSyncEvent.send(handTool, "greaseStart:" .. key, target)
    end
end

stopGreaseUse = function(handTool)
    local spec = ensureSpec(handTool)
    local use = spec.greaseUse
    if use == nil or use.phase == "detaching" then return end
    M.applyGreaseUseState(handTool, false, nil)
    if handTool.isServer then M.setGreaseGunActiveServer(handTool, false)
    elseif spec.isActive or isLocalOwner(handTool) then ADS_HandToolSyncEvent.send(handTool, "greaseStop", nil) end
end

local function updateGreaseUseClient(handTool, dt)
    local spec = ensureSpec(handTool)
    local use = spec.greaseUse
    if use == nil then return end
    local cfg = ADS_Config.HAND_TOOLS.GREASE_USE
    local owner = isLocalOwner(handTool)
    if owner and use.phase ~= "detaching" then
        -- The same point must stay aimed; a brief loss (occlusion flicker) is tolerated.
        if isAimedGreasePoint(handTool, use) then
            use.targetLostMs = 0
        else
            use.targetLostMs = (use.targetLostMs or 0) + math.max(dt or 0, 0)
        end
        if not spec.activatePressed
            or not handTool:getIsHeld() or (g_gui ~= nil and g_gui:getIsGuiVisible())
            or (g_localPlayer.getIsInVehicle ~= nil and g_localPlayer:getIsInVehicle())
            or use.targetLostMs > (cfg.TARGET_GRACE_MS or 0) then
            stopGreaseUse(handTool)
        end
    end
    use.elapsed = use.elapsed + math.max(dt or 0, 0)
    if use.phase == "attaching" and use.elapsed >= cfg.CONNECT_MS then use.phase = "attached" end
    if owner and use.phase == "attached" then
        spec.greaseDisplayUntil = (g_time or 0) + GREASE_DISPLAY_MS
    end
    if use.phase ~= "attaching" then clearGreaseConnectActivity(use) end
    if use.phase == "detaching" and use.elapsed >= cfg.DISCONNECT_MS then
        spec.greaseUse = nil
    elseif owner and ADS_Hud ~= nil and ADS_Hud.setHandActivity ~= nil and use.phase == "attaching" then
        ADS_Hud.setHandActivity(g_i18n:getText(spec.isLeverOiler and "ads_oiler_ready" or "ads_grease_gun_connecting"),
            math.min(use.elapsed / cfg.CONNECT_MS, 1), spec.isLeverOiler and M.CHAIN_ACTIVITY_ICON or GREASE_ACTIVITY_ICON)
        use.activityShown = true
    end
    handTool:raiseActive()
end

-- Reuse the held tool's look timer for idle points. Clicks still resolve
-- a fresh target and the running reload keeps its own periodic aim check.
updateGreaseReloadPoint = function(handTool, spec)
    spec.greaseReloadPoint = nil
    spec.nearbyGreaseCartridges = nil
    if activeReload ~= nil and activeReload.handTool == handTool then
        return true, not activeReload.awaitingServer and g_i18n:getText("button_cancel") or nil
    end
    if spec.greaseUse ~= nil then return false end
    local cartridge = findCartridgeTarget(handTool)
    spec.nearbyGreaseCartridges = findNearbyCartridges(handTool, cartridge)
    if cartridge == nil then return false end
    local oil = spec.isOilRefill
    local point = {cartridge = cartridge}
    local tier, available
    if not oil then tier, available = getCartridgeTier(cartridge) end
    local action = oil and g_i18n:getText("ads_oiler_refill")
        or string.format(g_i18n:getText("ads_hint_grease_reload"), getTierName(tier))
    point.title = action
    local reason = getReloadBlockKey(handTool, cartridge, spec)
    if reason ~= nil then
        point.blocked = true
        point.notice = g_i18n:getText(reason)
    elseif oil then
        -- With the bottle held, the aimed item is the receiving oiler instead.
        local volume = cartridge:getFillUnitFillLevel(GREASE_FILL_UNIT)
        local capacity = cartridge:getFillUnitCapacity(GREASE_FILL_UNIT)
        local unit = g_i18n:getText("ads_unit_ml_short")
        point.notice = g_i18n:getText("ads_filltype_chain_oil")
        point.detailIcon = "images/icons/service/consumables/chainOil.dds"
        if capacity and capacity > 0 then
            point.gauge, point.level = true, math.max(0, math.min(volume / capacity, 1))
            point.amount = string.format(g_i18n:getText("ads_activity_amount_liters"),
                ADS_Units.number(volume, "ml", 0), ADS_Units.number(capacity, "ml", 0), ADS_Units.label("ml", unit))
        else
            point.amount = ADS_Units.format(volume, "ml", unit, 0)
        end
    else
        point.title, point.notice = g_i18n:getText("ads_reload_cartridge_title"), getTierName(tier)
        point.greaseTier = tier
        local unit = ADS_Units.label("g", g_i18n:getText("ads_unit_gram_short"))
        point.amount = formatRoundedGreaseAmount(getCartridgeUnitGrams(cartridge, available), "g") .. " " .. unit
        local boxCount = getBoxCartridgeCount(cartridge)
        if boxCount ~= nil then
            point.summary = string.format(g_i18n:getText("ads_reload_cartridge_stock"), boxCount)
        end
        local grams, _, oldTier = M.getGunGrease(handTool)
        if oldTier ~= nil and grams > 0 then
            point.caution = string.format(g_i18n:getText("ads_reload_cartridge_loss"),
                formatRoundedGreaseAmount(grams, "g") .. " " .. unit)
        end
    end
    spec.greaseReloadPoint = point
    return true, not point.blocked and action or nil
end

--- Owner client: cartridge and presentation for the world marker.
function M.getGreaseReloadPoint(handTool)
    if handTool == nil or handTool.isDeleted then return end
    local spec = handTool[SPEC_NAME]
    if spec == nil or not spec.isActive or spec.greaseUse ~= nil
        or (spec.toolKind ~= "greaseGun" and spec.toolKind ~= "chainOilBottle") then return end

    local reload = activeReload
    if reload ~= nil and reload.handTool == handTool then
        if not reload.awaitingServer and not reload.cartridge.isDeleted then
            return reload.cartridge, reload.title, nil, false, getReloadProgress(reload), nil, spec.isOilRefill
        end
        return
    end
    local point = spec.greaseReloadPoint
    if point ~= nil and not point.cartridge.isDeleted then
        return point.cartridge, point.title, point.notice, point.blocked, nil, spec.nearbyGreaseCartridges, spec.isOilRefill, point
    end
    return nil, nil, nil, nil, nil, spec.nearbyGreaseCartridges, spec.isOilRefill
end

--- Read only the active proxy. Guns stream the owner's level separately from the parked item.
function M.getHeldSupply(handTool)
    local spec = handTool[SPEC_NAME]
    if spec == nil or not spec.isActive then return end
    if spec.toolKind == "chainOilBottle" then
        local item = getGunItem(handTool)
        if item == nil then return end
        return "chainOil", item:getFillUnitFillLevel(GREASE_FILL_UNIT), item:getFillUnitCapacity(GREASE_FILL_UNIT)
    elseif spec.toolKind == "greaseGun" then
        local amount, capacity, tier = M.getGunGrease(handTool)
        if spec.isLeverOiler then return "oiler", amount, capacity end
        return "grease", tier and amount or 0, capacity, tier
    end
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

    local vehicle = spec.greaseTargetVehicle
    local level = spec.greaseLevel or 0
    local pointGrams, shares = 0, nil
    if vehicle ~= nil and not vehicle.isDeleted and spec.greaseKeys ~= nil then
        for _, key in ipairs(spec.greaseKeys) do
            pointGrams = pointGrams + ADS_Consumables.getLubricationPointGrams(vehicle, key)
        end
        if not spec.isLeverOiler then shares = ADS_Consumables.getGreaseShares(vehicle, spec.greaseKeys) end
    end

    local levelBefore = spec.greaseLevelBeforeStroke
    if levelBefore ~= nil and levelBefore >= level then
        levelBefore = nil
    end

    local gunGrams, gunCapacity, gunTier = M.getGunGrease(handTool)
    return {
        title = g_i18n:getText("ads_grease_activity_" .. spec.greasePointName),
        isChainOil = spec.isLeverOiler,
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

local function hasConnectedJumperPair(spec)
    return spec.isPhysicalJumperCables and spec.connectedVehicleA ~= nil and spec.connectedVehicleB ~= nil
end

function M:shouldDeferJumperRelease()
    local spec = ensureSpec(self)
    -- Both ends may already be attached on the server while one is still loading here.
    return (spec.pendingJumperRequests or 0) > 0 or (spec.isPhysicalJumperCables
        and (spec.connectedVehicleA ~= nil or spec.pendingJumperVehicleAId ~= nil)
        and (spec.connectedVehicleB ~= nil or spec.pendingJumperVehicleBId ~= nil))
end

local function onLegacyJumperCablesLoaded(handTool, vehicles, loadingState)
    if loadingState == VehicleLoadingState.OK and vehicles ~= nil and vehicles[1] ~= nil then
        if handTool.isDeleted then
            vehicles[1]:delete()
        else
            handTool.canBeSaved = false
            ADS_Canisters.deleteProxyDeferred(handTool)
        end
    else
        Logging.warning("[ADS] Could not convert saved jumper cables to a physical item")
    end
end

local function migrateLegacyJumperCables(handTool, spec)
    -- An offline player's saved tool stays in their inventory until they join
    -- and the native holder lookup has resolved.
    if handTool.pendingHolderUniqueId ~= nil then return end

    spec.migrateJumperCables = nil
    local loading = VehicleLoadingData.new()
    loading:setFilename(JUMPER_CABLES_ITEM_FILENAME)
    loading:setOwnerFarmId(handTool:getOwnerFarmId())
    loading:setPropertyState(VehiclePropertyState.OWNED)

    local player = handTool:getCarryingPlayer()
    local holder = handTool:getHolder()
    local holderNode = player ~= nil and player.rootNode or (holder ~= nil and holder.holderNode or nil)
    if holderNode ~= nil and holderNode ~= 0 and entityExists(holderNode) then
        local x, y, z = localToWorld(holderNode, 0.6, 0.3, 0.8)
        loading:setPosition(x, y, z)
    elseif not ADS_Utils.setStoreDeliveryPlace(loading) then
        local x, y, z = ADS_Utils.getStoreDeliveryFallbackPosition()
        if x == nil then return end
        loading:setPosition(x, y, z)
    end
    loading:load(onLegacyJumperCablesLoaded, handTool)
end

local function canReleaseChargerLeads(source, player, target)
    local access = g_currentMission and g_currentMission.accessHandler
    return source ~= nil and player ~= nil and access ~= nil and access.canPlayerAccess ~= nil
        and access:canPlayerAccess(source, player)
        and (target == nil or access:canPlayerAccess(target, player))
end

local function hasFreeHandsOnFoot(player)
    return (player.getIsInVehicle == nil or not player:getIsInVehicle())
        and (player.getIsHoldingHandTool == nil or not player:getIsHoldingHandTool())
        and (player.getAreHandsHoldingObject == nil or not player:getAreHandsHoldingObject())
end

--- The same access/reach rules drive the empty-hands hint and the server
--- request. Only the parked mobile tool's current target can be disconnected.
function M.canDisconnectMobileCharger(tool, target, player)
    local spec = tool ~= nil and tool[SPEC_NAME] or nil
    target = normalizeConnectedVehicle(target)
    local tethered = tool ~= nil and tool.spec_tethered or nil
    local holder = tethered ~= nil and tethered.attachedHolder or nil
    if spec == nil or not spec.isMobileChargerCables or target == nil
        or spec.connectedVehicleA ~= target or holder == nil or holder:getHandTool() ~= tool
        or holder.parent == nil or holder.parent.isDeleted
        or player == nil or player.rootNode == nil or tool.isDeleted or target.isDeleted then
        return false
    end
    return hasFreeHandsOnFoot(player)
        and getTargetPlayerDistance(target, player) <= math.max(getRaycastDistance() + 1, 6)
        and canReleaseChargerLeads(holder.parent, player, target)
end

--- Releasing parked clamps at the charger itself: the player stands at the
--- charger (MOBILE_CHARGER.STORE_REACH), however far the connected target is.
function M.canStoreMobileCharger(tool, player)
    local spec = tool ~= nil and tool[SPEC_NAME] or nil
    local tethered = tool ~= nil and tool.spec_tethered or nil
    local holder = tethered ~= nil and tethered.attachedHolder or nil
    if spec == nil or not spec.isMobileChargerCables or spec.connectedVehicleA == nil
        or holder == nil or holder:getHandTool() ~= tool or holder.parent == nil or holder.parent.isDeleted
        or player == nil or player.rootNode == nil or tool.isDeleted then
        return false
    end
    if ADS_FieldServiceSkid ~= nil and ADS_FieldServiceSkid.isStation(holder.parent) then
        return ADS_FieldServiceSkid.canDisconnectChargerAtHolder(holder, player)
    end
    return hasFreeHandsOnFoot(player)
        and getObjectDistance(player, holder.parent) <= (ADS_Config.HAND_TOOLS.MOBILE_CHARGER.STORE_REACH or 3)
        and canReleaseChargerLeads(holder.parent, player)
end

local function canReleaseParkedClamps(tool, spec, state, target, player)
    if state == "jumperStore" then
        return normalizeConnectedVehicle(target) == spec.connectedVehicleA and M.canStoreMobileCharger(tool, player)
    end
    return state == "jumperDisconnect" and M.canDisconnectMobileCharger(tool, target, player)
end

--- Client: release the parked charger clamps ("jumperDisconnect" into the
--- hands from the target, "jumperStore" into the pocket at the charger).
function M.requestParkedChargerAction(tool, state, target)
    local spec = tool ~= nil and tool[SPEC_NAME] or nil
    if spec == nil or not canReleaseParkedClamps(tool, spec, state, target, g_localPlayer) then return end
    spec.localReleaseRequested = true
    if state == "jumperDisconnect" then
        -- equip the clamps once the native holder transfer reaches this client
        spec.equipOnHandoverMs = ADS_Config.HAND_TOOLS.MOBILE_CHARGER.HANDOVER_GRACE_MS or 2000
    end
    tool:raiseActive()
    if tool.isServer then
        tool:handleJumperCablesActionServer(state, target)
    else
        ADS_JumperCablesEvent.sendRequest(tool, state, target)
    end
end

local function getJumperTargetRejectState(vehicle, isMobileCharger)
    if vehicle == nil then
        return "jumperInvalid"
    end
    local root = vehicle.getRootVehicle ~= nil and vehicle:getRootVehicle() or vehicle
    if isMobileCharger and ADS_ConsumablePack ~= nil and ADS_ConsumablePack.isPack ~= nil
        and ADS_ConsumablePack.isPack(root) then
        if ADS_ConsumablePack.getChargerSource ~= nil and ADS_ConsumablePack.getChargerSource(root) ~= nil then
            return "jumperAlreadyConnected"
        end
        return "jumperInvalid"
    end
    local spec = root.spec_AdvancedDamageSystem
    if spec == nil then
        return "jumperInvalid"
    end
    if ADS_Electrical ~= nil and ADS_Electrical.areBatteryTerminalsDisconnected ~= nil
        and ADS_Electrical.areBatteryTerminalsDisconnected(root) then
        return "jumperTerminalsDisconnected"
    end
    if ADS_Consumables ~= nil and ADS_Consumables.isConsumableApplicable ~= nil
        and ADS_Consumables.isConsumableInstalled ~= nil
        and ADS_Consumables.isConsumableApplicable(root, "battery")
        and not ADS_Consumables.isConsumableInstalled(root, "battery") then
        return "jumperNoBattery"
    end
    if spec.externalPowerConnection ~= nil then
        return "jumperAlreadyConnected"
    end
    return "jumperInvalid"
end

function M:handleJumperCablesActionServer(state, targetVehicle, connection)
    if not self.isServer then
        return false
    end

    local spec = ensureSpec(self)
    if spec.toolKind ~= "jumperCables" then
        return false
    end
    local grip = spec.isPhysicalJumperCables and self[ADS_Canisters.HAND_TOOL_SPEC_NAME] or nil
    if grip ~= nil and grip.isReleased then return false end

    local parkedDisconnect = (state == "jumperDisconnect" or state == "jumperStore") and spec.isMobileChargerCables
    local player = self.getCarryingPlayer ~= nil and self:getCarryingPlayer() or nil
    if parkedDisconnect then player = g_localPlayer end
    if connection ~= nil then
        local connectionPlayer = g_currentMission ~= nil and g_currentMission.connectionsToPlayer ~= nil
            and g_currentMission.connectionsToPlayer[connection] or nil
        if connectionPlayer == nil or (not parkedDisconnect and player ~= connectionPlayer) then
            return false
        end
        player = connectionPlayer
    end
    if parkedDisconnect then
        if not canReleaseParkedClamps(self, spec, state, targetVehicle, player) then return false end
        local target = spec.connectedVehicleA
        ADS_Electrical.clearMobileChargerConnection(target, getMobileChargerSource(self))
        spec.connectedVehicleA = nil
        if state == "jumperDisconnect" and player.getCanPickupHandTool ~= nil and player:getCanPickupHandTool(self) then
            -- into the hands; the unheld-return check waits for the owner to equip
            spec.chargerReturnMs = -(ADS_Config.HAND_TOOLS.MOBILE_CHARGER.HANDOVER_GRACE_MS or 2000)
            self:setHolder(player, true)
            self:raiseActive()
            if player == g_localPlayer and player.setCurrentHandTool ~= nil then
                player:setCurrentHandTool(self)
            end
        end
        broadcastJumperCablesState(self, "jumperDisconnected", target)
        return true
    end

    local resultState = "jumperInvalid"
    local vehicle = targetVehicle

    if state ~= "jumperInteract" and not parkedDisconnect then
        return false
    end

    -- Exclusion and sale status do not prevent cleanup. Connecting must not change the
    -- seller's battery or use it as a power source for another vehicle.
    local normalizedTarget = normalizeConnectedVehicle(vehicle)
    local isDisconnect = normalizedTarget ~= nil
        and (normalizedTarget == spec.connectedVehicleA or normalizedTarget == spec.connectedVehicleB)
    if not isDisconnect and (isPowerVehicleExcluded(normalizedTarget)
        or (normalizedTarget ~= vehicle and isPowerVehicleExcluded(vehicle))) then
        broadcastJumperCablesState(self, "jumperInvalid", vehicle)
        return false
    end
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
            and getTargetPlayerDistance(vehicle, player) <= maxPlayerDistance

        if not canAccess or (isDisconnect and not canReleaseChargerLeads(source, player)) then
            resultState = "jumperNoAccess"
        elseif not isInReach then
            resultState = "jumperPlayerTooFar"
        elseif vehicle == spec.connectedVehicleA then
            ADS_Electrical.clearMobileChargerConnection(vehicle, source)
            spec.connectedVehicleA = nil
            resultState = "jumperDisconnected"
        elseif spec.connectedVehicleA ~= nil then
            resultState = "chargerAlreadyConnected"
        elseif source == nil or isPowerVehicleExcluded(source) or isDailyChargerSelfTarget(source, vehicle) then
            resultState = "jumperInvalid"
        elseif ADS_FieldServiceSkid ~= nil and ADS_FieldServiceSkid.isStation(source)
            and not ADS_FieldServiceSkid.canUseToolSupply(self, player) then
            resultState = "jumperNoAccess"
        elseif not ADS_Electrical.isValidMobileChargerTarget(vehicle) then
            resultState = getJumperTargetRejectState(vehicle, true)
        else
            if not isMobileChargerInRange(source, vehicle) then
                resultState = "chargerTooFar"
            elseif ADS_Electrical.establishMobileChargerConnection(vehicle, source) then
                spec.connectedVehicleA = vehicle
                self:raiseActive()
                resultState = "jumperConnected"
            else
                resultState = getJumperTargetRejectState(vehicle, true)
            end
        end

        broadcastJumperCablesState(self, resultState, vehicle)
        if resultState == "jumperConnected" then parkConnectedChargerCables(self, spec) end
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
        local rejectState = getJumperTargetRejectState(vehicle, false)
        if rejectState ~= "jumperInvalid" then
            resultState = rejectState
        else
            spec.connectedVehicleA = vehicle
            resultState = "jumperSelected"
        end

    elseif spec.connectedVehicleA == nil or spec.connectedVehicleB == nil then
        local firstVehicle = spec.connectedVehicleA or spec.connectedVehicleB
        local isValid, reason = ADS_Electrical.isValidPowerPair(firstVehicle, vehicle)

        if not isValid then
            if reason == "TOO_FAR" then
                resultState = "jumperTooFar"
            elseif reason == "TERMINALS_DISCONNECTED" then
                resultState = "jumperTerminalsDisconnected"
            else
                resultState = getJumperTargetRejectState(vehicle, false)
            end
        else
            if spec.connectedVehicleB == nil then
                spec.connectedVehicleB = vehicle
            else
                spec.connectedVehicleA = vehicle
            end

            if firstVehicle:establishExternalPowerConnection(vehicle) then
                resultState = "jumperConnected"
                if spec.isPhysicalJumperCables then self:raiseActive() end
            else
                if spec.connectedVehicleA == vehicle then
                    spec.connectedVehicleA = nil
                elseif spec.connectedVehicleB == vehicle then
                    spec.connectedVehicleB = nil
                end

                local rejectState = getJumperTargetRejectState(vehicle, false)
                if rejectState == "jumperInvalid" then
                    rejectState = getJumperTargetRejectState(firstVehicle, false)
                end
                resultState = rejectState
            end
        end
    else
        resultState = "jumperFull"
    end

    broadcastJumperCablesState(self, resultState, vehicle)
    return resultState == "jumperSelected" or resultState == "jumperConnected" or resultState == "jumperDisconnected"
end

-- A battery pack can be registered before its grade and clamp nodes exist.
-- Only a nonzero, unresolved ID needs another update. Local calls pass objects.
local function resolveJumperEndpoint(id, object)
    if id == nil then return object end
    if id == 0 then return nil end
    local vehicle = NetworkUtil.getObject(id)
    if vehicle == nil or (vehicle.getIsSynchronized ~= nil and not vehicle:getIsSynchronized()) then
        return nil, id
    end
    return vehicle
end

function M:applyJumperCablesState(state, targetVehicle, connectedVehicleA, connectedVehicleB, idA, idB)
    local spec = ensureSpec(self)
    spec.connectedVehicleA, spec.pendingJumperVehicleAId = resolveJumperEndpoint(idA, connectedVehicleA)
    spec.connectedVehicleB, spec.pendingJumperVehicleBId = resolveJumperEndpoint(idB, connectedVehicleB)
    if spec.isPhysicalJumperCables then
        if spec.pendingJumperRequests ~= nil and state ~= "jumperSync" and state ~= "jumperAutoDisconnected" then
            spec.pendingJumperRequests = math.max(spec.pendingJumperRequests - 1, 0)
        end
    end
    if spec.isPhysicalJumperCables or spec.pendingJumperVehicleAId ~= nil or spec.pendingJumperVehicleBId ~= nil then
        self:raiseActive()
    end
    if ADS_MobileCharger ~= nil then ADS_MobileCharger.onCableStateChanged(self) end
    updateJumperCablesVisibility(self)
    updateJumperRopes(self, spec)

    local isLocalCarrier = self.isClient and g_localPlayer ~= nil and self.getCarryingPlayer ~= nil
        and self:getCarryingPlayer() == g_localPlayer
    if self.isClient and spec.isMobileChargerCables and state == "jumperDisconnected" and not isLocalCarrier then
        -- released parked clamps: nobody carries them (yet) on this peer
        if spec.samples ~= nil and spec.samples.jumperCablesDisconnect ~= nil and ADS_Audio ~= nil then
            ADS_Audio.play(self, "tool.jumperCables.disconnect")
        end
        if spec.localReleaseRequested and targetVehicle ~= nil and targetVehicle.getFullName ~= nil then
            showToolNotice(string.format(g_i18n:getText("ads_jumper_cables_disconnected"),
                targetVehicle:getFullName()), "info")
        end
        spec.localReleaseRequested = nil
        return
    end
    spec.localReleaseRequested = nil

    if not isLocalCarrier then
        return
    end

    local targetName = targetVehicle ~= nil and targetVehicle.getFullName ~= nil and targetVehicle:getFullName() or nil
    local firstVehicle = spec.connectedVehicleA or spec.connectedVehicleB
    local firstVehicleName = firstVehicle ~= nil and firstVehicle.getFullName ~= nil and firstVehicle:getFullName() or nil

    if state == "jumperSelected" and targetName ~= nil then
        showToolNotice(string.format(g_i18n:getText("ads_jumper_cables_connected"), targetName), "info")
        if spec.samples ~= nil and spec.samples.jumperCablesConnect ~= nil then
            if ADS_Audio ~= nil then ADS_Audio.play(self, "tool.jumperCables.connect") end
        end
    elseif state == "jumperConnected" and targetName ~= nil then
        local kind = "info"
        local text = string.format(g_i18n:getText("ads_jumper_cables_connected"), targetName)
        if spec.isMobileChargerCables and ADS_MobileCharger ~= nil then
            local source = getMobileChargerSource(self)
            if ADS_MobileCharger.getAvailableAh(source) <= 0 then
                kind = "warning"
                local needsMains = ADS_MobileCharger.isPortable(source)
                text = g_i18n:getText(needsMains and "ads_chargerMains_required" or "ads_chargerMains_empty")
            end
        end
        showToolNotice(text, kind)
        if spec.samples ~= nil and spec.samples.jumperCablesConnect ~= nil then
            if ADS_Audio ~= nil then ADS_Audio.play(self, "tool.jumperCables.connect") end
        end
        if spec.samples ~= nil and spec.samples.jumperCablesSparks ~= nil then
            if ADS_Audio ~= nil then ADS_Audio.play(self, "tool.jumperCables.sparks") end
        end
    elseif state == "jumperDisconnected" and targetName ~= nil then
        showToolNotice(string.format(g_i18n:getText("ads_jumper_cables_disconnected"), targetName), "info")
        if spec.samples ~= nil and spec.samples.jumperCablesDisconnect ~= nil then
            if ADS_Audio ~= nil then ADS_Audio.play(self, "tool.jumperCables.disconnect") end
        end
    elseif state == "jumperAutoDisconnected" then
        showToolNotice(g_i18n:getText("ads_jumper_cables_auto_disconnected"), "stopped")
        if spec.samples ~= nil and spec.samples.jumperCablesDisconnect ~= nil then
            if ADS_Audio ~= nil then ADS_Audio.play(self, "tool.jumperCables.disconnect") end
        end
    elseif state == "jumperTooFar" and targetName ~= nil and firstVehicleName ~= nil then
        showToolNotice(string.format(g_i18n:getText("ads_jumper_cables_is_too_far"), targetName, firstVehicleName))
    elseif state == "jumperFull" and spec.connectedVehicleA ~= nil and spec.connectedVehicleB ~= nil then
        showToolNotice(string.format(g_i18n:getText("ads_jumper_cables_both_already_connected"), spec.connectedVehicleA:getFullName(), spec.connectedVehicleB:getFullName()))
    elseif state == "vehicleForSale" then
        showToolNotice(g_i18n:getText("ads_ws_error_vehicleForSale"))
    elseif state == "chargerTooFar" then
        showToolNotice(getMobileChargerRangeText(getMobileChargerSource(self)))
    elseif state == "chargerAlreadyConnected" and spec.connectedVehicleA ~= nil and spec.connectedVehicleA.getFullName ~= nil then
        showToolNotice(string.format(g_i18n:getText("ads_charger_cables_already_connected"),
            spec.connectedVehicleA:getFullName()))
    elseif state == "jumperTerminalsDisconnected" then
        showToolNotice(g_i18n:getText("ads_battery_terminals_disconnected_warning"))
    elseif state == "jumperNoBattery" then
        showToolNotice(g_i18n:getText("ads_jumper_cables_no_battery"))
    elseif state == "jumperAlreadyConnected" then
        showToolNotice(g_i18n:getText("ads_jumper_cables_already_connected"))
    elseif state == "jumperNoAccess" then
        showToolNotice(g_i18n:getText("ads_jumper_cables_no_access"))
    elseif state == "jumperPlayerTooFar" then
        showToolNotice(g_i18n:getText("ads_jumper_cables_player_too_far"))
    elseif state == "jumperInvalid" then
        showToolNotice(g_i18n:getText("ads_jumper_cables_impossible_to_connect"))
    end
end

-- ==========================================================
--                       INPUT HANDLING
-- ==========================================================

-- ----------------------------------------------------------
--                       HELD LIFECYCLE
-- ----------------------------------------------------------

function M:onHeldStart()
    if self.isServer and M.startCompressorRefill(self) and ADS_Electricity then
        ADS_Electricity.toolChanged(self)
    end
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
    spec.greaseReloadPoint = nil
    spec.nearbyGreaseCartridges = nil
    spec.actionHintText = nil
    spec.actionNoticeText = nil
    spec.actionContextText, spec.actionTargetName = nil, nil
    self:raiseActive()

    if spec.toolKind == 'jumperCables' and self.isClient and spec.connectedVehicleA ~= nil and spec.connectedVehicleB ~= nil then
        showToolNotice(string.format(g_i18n:getText("ads_jumper_cables_both_already_connected"), spec.connectedVehicleA:getFullName(), spec.connectedVehicleB:getFullName()))
    end

    log_dbg("Hand tool equipped:", getToolKind(self))
end

function M:onHeldEnd()
    local spec = ensureSpec(self)
    stopAirCompressorMotor(spec)
    spec.airMotorRemoteActive = nil
    if spec.toolKind == "airBlower" and self.isServer then M.setAirBlowerActiveServer(self, false) end
    spec.refillUntil = nil
    if spec.toolKind == "airBlower" and self.isServer and ADS_Electricity then ADS_Electricity.toolChanged(self) end
    if spec.toolKind == "greaseGun" then
        if self.isServer then M.setGreaseGunActiveServer(self, false) end
        stopGreaseUse(self)
        spec.greaseUse = nil
    end
    resetGreaseGunAnimation(self)

    if not self.isServer and spec.toolKind == "airBlower" and spec.lastSentNetworkState == "start" then
        sendHandToolStateToServer(self, "stop", true)
    end

    if spec.toolKind == "greaseGun" or spec.toolKind == "chainOilBottle" then
        cancelReload(self, spec.isActive)
    end

    if spec.isMobileChargerCables then
        -- keep updating: unheld free clamps return to the charger (onUpdate)
        spec.chargerReturnMs = 0
        self:raiseActive()
    end

    spec.isActive = false
    spec.greaseReloadPoint = nil
    spec.nearbyGreaseCartridges = nil
    spec.activatePressed = false
    spec.serverUseActive = false
    spec.serverTargetVehicle = nil
    spec.lastAirBlowerHintKey = nil
    spec.lastSentUseTargetVehicle = nil
    spec.actionHintText = nil
    spec.actionNoticeText = nil
    spec.actionContextText, spec.actionTargetName = nil, nil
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

    if spec.toolKind == "chainOilBottle" then
        if isPressed then requestGreaseUse(self) end
        return
    end

    -- Holding connects once, then the server supplies regularly spaced doses.
    if spec.toolKind == "greaseGun" then
        if isPressed then
            requestGreaseUse(self)
        else
            stopGreaseUse(self)
        end
        return
    end

    -- Vehicle air gun: the aimed air outlet point owns the click (connect, or the
    -- disconnect choices); without air the press explains the restriction.
    if spec.isVehicleAirGun and isPressed then
        local player = self:getCarryingPlayer()
        if ADS_ServicePointHud ~= nil and ADS_ServicePointHud.handleAirGunClick ~= nil
            and ADS_ServicePointHud.handleAirGunClick(player, self) then
            spec.activatePressed = false
            return
        end
        local blockText = getAirSupplyBlockText(self, spec)
        if blockText ~= nil then
            spec.activatePressed = false
            if self.isClient then showToolNotice(blockText) end
            return
        end
    end

    -- The compressor is not plugged in: the press only says so.
    if isPressed and spec.toolKind == "airBlower" and not spec.isVehicleAirGun then
        local blockText = getAirSupplyBlockText(self, spec)
        if blockText ~= nil then
            spec.activatePressed = false
            if self.isClient then showToolNotice(blockText) end
            return
        end
    end

    if not isPressed then
        if spec.toolKind == "airBlower" then
            if self.isServer then
                M.setAirBlowerActiveServer(self, false)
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
            M.setAirBlowerActiveServer(self, true)
        else
            sendHandToolStateToServer(self, "start")
        end
    end

    local vehicle = getRaycastVehicle(self, getRaycastDistance())

    if vehicle ~= nil and spec.toolKind == "jumperCables" then
        if spec.isMobileChargerCables then
            local target = normalizeConnectedVehicle(vehicle)
            if target ~= spec.connectedVehicleA and isDailyChargerSelfTarget(getMobileChargerSource(self), target) then
                showToolNotice(g_i18n:getText("ads_jumper_cables_impossible_to_connect"))
                return
            end
        end
        local isLooseBattery = spec.isMobileChargerCables
            and vehicle.getBatteryChargingState ~= nil and vehicle:getBatteryChargingState() ~= nil
        if vehicle.spec_AdvancedDamageSystem ~= nil or isLooseBattery then
            if self.isServer then
                self:handleJumperCablesActionServer("jumperInteract", vehicle)
            else
                -- The player may enter the recipient before the server replies.
                if spec.isPhysicalJumperCables then
                    spec.pendingJumperRequests = (spec.pendingJumperRequests or 0) + 1
                end
                ADS_JumperCablesEvent.sendRequest(self, "jumperInteract", vehicle)
            end
        else
            showToolNotice(g_i18n:getText("ads_jumper_cables_impossible_to_connect"))
        end
    end

    if vehicle ~= nil and spec.toolKind == "airBlower" then
        local needsBlowOut, isAlreadyClean, _, isFilter = getAirBlowerTargetState(vehicle)

        if ADS_UsedVehicles ~= nil and ADS_UsedVehicles.isVehicleForSale(vehicle) then
            if self.isClient then
                showToolNotice(g_i18n:getText("ads_ws_error_vehicleForSale"))
            end
        elseif isContractWorkLocked(vehicle) then
            if self.isClient then
                showToolNotice(ADS_RepairContracts.getWorkLockText())
            end
        elseif not needsBlowOut and self.isClient then
            showToolNotice(string.format(g_i18n:getText("ads_air_blower_cleaning_not_require"), vehicle:getFullName()))
        elseif isAlreadyClean and self.isClient and (isFilter or isAimingAtBlowOutZone(spec, vehicle)) then
            -- "Already clean" only when aimed into a radiator or air intake zone; off the zones
            -- the blowing itself says where to aim.
            showToolNotice(string.format(getAirBlowerCleanText(isFilter), vehicle:getFullName()))
        end
    end

    if vehicle == nil then
        if spec.toolKind == "airBlower" and self.isClient then
            showToolNotice(g_i18n:getText("ads_air_blower_no_vehicle"))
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
    local isLooseBattery = spec.isMobileChargerCables and vehicle ~= nil
        and vehicle.getBatteryChargingState ~= nil and vehicle:getBatteryChargingState() ~= nil
    if vehicle ~= nil and (vehicle.spec_AdvancedDamageSystem ~= nil or isFilter or isLooseBattery)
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
    if spec.migrateJumperCables then migrateLegacyJumperCables(self, spec) end
    if spec.pendingJumperVehicleAId ~= nil or spec.pendingJumperVehicleBId ~= nil then
        local a, pendingA = resolveJumperEndpoint(spec.pendingJumperVehicleAId, spec.connectedVehicleA)
        local b, pendingB = resolveJumperEndpoint(spec.pendingJumperVehicleBId, spec.connectedVehicleB)
        if pendingA == nil and pendingB == nil then
            -- Restore presentation without replaying the live event or acknowledging another request.
            M.applyJumperCablesState(self, "jumperSync", nil, a, b)
        else
            self:raiseActive()
        end
    end
    if spec.airSupplyPendingId ~= nil then
        local vehicle = NetworkUtil.getObject(spec.airSupplyPendingId)
        if vehicle ~= nil then
            M.applyAirSupplyState(self, "airSupplySync", vehicle)
        else
            self:raiseActive()
        end
    end
    updateAirSupplyServer(self, spec, dt)
    if self.isServer and spec.toolKind == "airBlower" and spec.serverUseActive and not isAirSupplied(self, spec) then
        M.setAirBlowerActiveServer(self, false)
    end
    -- The engine stopped, the hose came off or the compressor was unplugged while blowing: stop, say why once.
    if spec.toolKind == "airBlower" and spec.activatePressed and not isAirSupplied(self, spec) then
        spec.activatePressed = false
        if self.isServer then
            M.setAirBlowerActiveServer(self, false)
        else
            sendHandToolStateToServer(self, "stop")
        end
        local blockText = getAirSupplyBlockText(self, spec)
        -- A lost hose already reported the vehicle and reason in applyAirSupplyState.
        if blockText ~= nil and self.isClient and (not spec.isVehicleAirGun or spec.airSupplyVehicle ~= nil) then
            showToolNotice(blockText, "stopped")
        end
    end
    if spec.airHoseEnd ~= nil then
        updateAirBlowerHose(self, spec)
        updateAirCompressorMotor(self, spec, dt)
    end
    local isUsing = spec.activatePressed or (self.isServer and spec.serverUseActive)
    local isOperational = spec.isActive or (self.isServer and spec.serverUseActive)
    if self.isServer and spec.toolKind == "greaseGun" then updateGreaseUseServer(self, dt) end

    if self.isServer and spec.isMobileChargerCables and spec.connectedVehicleA ~= nil then
        updateConnectedChargerCables(self, spec, dt)
    end

    if self.isClient and spec.equipOnHandoverMs ~= nil then
        spec.equipOnHandoverMs = spec.equipOnHandoverMs - dt
        local carrier = self.getCarryingPlayer ~= nil and self:getCarryingPlayer() or nil
        if carrier ~= nil and carrier == g_localPlayer and not self:getIsHeld() and carrier.setCurrentHandTool ~= nil then
            carrier:setCurrentHandTool(self)
            spec.equipOnHandoverMs = nil
        elseif spec.equipOnHandoverMs <= 0 or (carrier == g_localPlayer and self:getIsHeld()) then
            spec.equipOnHandoverMs = nil
        else
            self:raiseActive()
        end
    end

    -- Return an unequipped tethered tool through the native holder transfer.
    if self.isServer and (spec.airHoseEnd ~= nil or (spec.isMobileChargerCables and spec.connectedVehicleA == nil)) then
        local tethered = self.spec_tethered
        local holder = tethered ~= nil and tethered.attachedHolder or nil
        if holder ~= nil and holder:getHandTool() ~= self and self.getIsHeld ~= nil and not self:getIsHeld()
            and self.setHolder ~= nil then
            spec.tetheredReturnMs = (spec.tetheredReturnMs or 0) + dt
            local config = spec.airHoseEnd ~= nil and ADS_Config.HAND_TOOLS.AIR_GUN or ADS_Config.HAND_TOOLS.MOBILE_CHARGER
            if spec.tetheredReturnMs >= (config.RETURN_UNHELD_MS or 300) then
                spec.tetheredReturnMs = 0
                self:setHolder(holder)
            else
                self:raiseActive()
            end
        else
            spec.tetheredReturnMs = 0
        end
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
        broadcastJumperCablesState(self, "jumperSync", nil)
    end

    if self.isServer and hasConnectedJumperPair(spec) then
        self:raiseActive()
    end

    -- spec.isActive is only set for the local owner (onHeldStart).
    if spec.isActive and self.isClient then
        updateActionHint(self, dt)
    end

    if spec.toolKind == "jumperCables" and self.isClient then
        updateJumperRopes(self, spec)
        updateClampJaws(self, dt)
    end

    if spec.toolKind == "chainOilBottle" then
        if spec.isActive then updateReloadClient(self, dt) end
        return
    end

    -- The rest of the update belongs to the air blower.
    if spec.toolKind == "greaseGun" then
        if self.isClient then updateGreaseUseClient(self, dt) end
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
        stopAirBlowerDust(self, dt)
        return
    end

    if not isUsing then
        spec.lastAirBlowerHintKey = nil
        setToolSoundState(self, false)
        setAirResistanceSoundState(self, false)
        stopAirBlowerDust(self, dt)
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
        if vehicle == nil or (vehicle.getAirFilterCleaningState == nil and vehicle.spec_AdvancedDamageSystemImplement == nil) then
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
        stopAirBlowerDust(self, dt)
        return
    end

    if spec.toolKind == "airBlower" then
        local needsBlowOut, isAlreadyClean, _, isFilter = getAirBlowerTargetState(vehicle)
        if self.isServer and isFilter and not canReachAirFilter(self, vehicle) then
            spec.serverTargetVehicle = nil
            needsBlowOut = false
        end
        -- The gun's own raycast (owner, host) must hit a radiator or air intake zone; a remote
        -- carrier's target was checked against the zones when the server accepted it.
        local canClean = needsBlowOut
        if canClean and not isFilter and targetDistance ~= nil then
            canClean = isAimingAtBlowOutZone(spec, vehicle)
        end
        local vehicleId = tostring(vehicle.uniqueId or vehicle.id or vehicle.rootNode or vehicle:getFullName())
        local hintKey = nil

        local forSale = ADS_UsedVehicles ~= nil and ADS_UsedVehicles.isVehicleForSale(vehicle)
        if forSale then
            hintKey = vehicleId .. ":for_sale"
            if spec.lastAirBlowerHintKey ~= hintKey and self.isClient then
                showToolNotice(g_i18n:getText("ads_ws_error_vehicleForSale"))
            end
        elseif isContractWorkLocked(vehicle) then
            hintKey = vehicleId .. ":contract_locked"
            if spec.lastAirBlowerHintKey ~= hintKey and self.isClient then
                showToolNotice(ADS_RepairContracts.getWorkLockText())
            end
        elseif not needsBlowOut then
            hintKey = vehicleId .. ":not_require"
            if spec.lastAirBlowerHintKey ~= hintKey then
                if self.isClient then
                    showToolNotice(string.format(g_i18n:getText("ads_air_blower_cleaning_not_require"), vehicle:getFullName()))
                end
            end
        elseif not isFilter and not canClean then
            -- Off the radiator and air intake zones: say where to aim, clean or not.
            hintKey = vehicleId .. ":aim_zone"
            if spec.lastAirBlowerHintKey ~= hintKey and self.isClient then
                showToolNotice(getBlowOutAimText(vehicle))
            end
        elseif isAlreadyClean then
            hintKey = vehicleId .. ":already_clean"
            if spec.lastAirBlowerHintKey ~= hintKey then
                if self.isClient then
                    showToolNotice(string.format(getAirBlowerCleanText(isFilter), vehicle:getFullName()))
                end
            end
        end

        spec.lastAirBlowerHintKey = hintKey
        setActionText(self, isFilter and g_i18n:getText("ads_air_filter_clean_action") or spec.activateText)
        setAirResistanceSoundState(self, true)

        if not self.isServer then
            local targetVehicle = not forSale and canClean and not isAlreadyClean and vehicle or nil
            sendHandToolStateToServer(self, "use", false, targetVehicle)
        end

        if self.isServer and canClean and not forSale and not isAlreadyClean then
            if isFilter then
                vehicle:cleanAirFilterServer(dt)
            else
                vehicle:cleanRadiatorAndAirIntake(dt)
            end
        end

        if self.isClient then
            local _, _, cleaningDust = getAirBlowerTargetState(vehicle)
            local hasCleaningDust = not forSale and canClean and cleaningDust > 0

            if isFilter and hasCleaningDust then
                if spec.dustParticleSystem ~= nil then ParticleUtil.setEmittingState(spec.dustParticleSystem, false) end
                resetDustEmitterPosition(self)
                updateFilterDust(self, dt, vehicle, cleaningDust)
                updateBlowOutDust(self, dt)
            elseif not isFilter and hasCleaningDust then
                -- Fan dust puffs at the hit point, sideways across the air jet.
                if spec.dustParticleSystem ~= nil then ParticleUtil.setEmittingState(spec.dustParticleSystem, false) end
                resetDustEmitterPosition(self)
                updateBlowOutDust(self, dt, vehicle, cleaningDust)
                updateFilterDust(self, dt)
            else
                stopAirBlowerDust(self, dt)
            end
        end
    else
        setAirResistanceSoundState(self, false)
        stopAirBlowerDust(self, dt)
        return
    end
end

-- ==========================================================
--                     GREASE GUN STREAMS
-- ==========================================================

-- Server -> clients: the stroke counter and the level after the last
-- stroke. A new count is one stroke: everyone hears it, the owner shows it.
-- Counters on the wire start at zero for each observer. Remember the
-- server counts at initial sync so the first update contains only new
-- actions. Weak keys release disconnected observers without a polling pass.

-- Joining observers see attached hoses and leads without replaying connection
-- sounds. Sessions are transient and are never saved.
function M:onWriteStream(streamId, connection)
    local spec = ensureSpec(self)
    if spec.toolKind == "greaseGun" and connection ~= nil and not connection:getIsServer() then
        local strokes, reloads = spec.greaseStrokeCount or 0, spec.greaseReloadCount or 0
        if strokes ~= 0 or reloads ~= 0 then
            spec.greaseJoinCounts = spec.greaseJoinCounts or setmetatable({}, {__mode = "k"})
            spec.greaseJoinCounts[connection] = {strokes = strokes, reloads = reloads}
        elseif spec.greaseJoinCounts ~= nil then
            spec.greaseJoinCounts[connection] = nil
        end
    end
    local use = spec.serverGreaseUse
    if streamWriteBool(streamId, use ~= nil) then
        NetworkUtil.writeNodeObject(streamId, use.vehicle)
        streamWriteFloat32(streamId, math.min(use.elapsed, ADS_Config.HAND_TOOLS.GREASE_USE.CONNECT_MS))
    end
    if spec.isPhysicalJumperCables then
        if streamWriteBool(streamId, spec.connectedVehicleA ~= nil) then
            NetworkUtil.writeNodeObject(streamId, spec.connectedVehicleA)
        end
        if streamWriteBool(streamId, spec.connectedVehicleB ~= nil) then
            NetworkUtil.writeNodeObject(streamId, spec.connectedVehicleB)
        end
    elseif spec.isMobileChargerCables then
        -- Charger leads are permanently tethered at the other end.
        local target = spec.connectedVehicleA
        if streamWriteBool(streamId, target ~= nil and not target.isDeleted) then
            NetworkUtil.writeNodeObject(streamId, target)
        end
    end
    -- A joining peer draws an already connected vehicle air gun's hose (transient, never saved).
    if spec.isVehicleAirGun then
        local vehicle = spec.airSupplyVehicle
        if streamWriteBool(streamId, vehicle ~= nil and not vehicle.isDeleted) then
            NetworkUtil.writeNodeObject(streamId, vehicle)
        end
    end
end

function M:onReadStream(streamId, connection)
    if streamReadBool(streamId) then
        local vehicle = NetworkUtil.readNodeObject(streamId)
        local elapsed = streamReadFloat32(streamId)
        M.applyGreaseUseState(self, true, vehicle, elapsed)
    end
    local spec = ensureSpec(self)
    if spec.toolKind == "greaseGun" and not self.isServer then
        spec.greaseStrokeCount, spec.greaseReloadCount = 0, 0
    end
    if spec.isPhysicalJumperCables or spec.isMobileChargerCables then
        spec.pendingJumperVehicleAId = streamReadBool(streamId) and NetworkUtil.readNodeObjectId(streamId) or nil
        spec.pendingJumperVehicleBId = spec.isPhysicalJumperCables and streamReadBool(streamId)
            and NetworkUtil.readNodeObjectId(streamId) or nil
        if spec.pendingJumperVehicleAId ~= nil or spec.pendingJumperVehicleBId ~= nil then
            updateJumperCablesVisibility(self)
            self:raiseActive()
        end
    end
    if spec.isVehicleAirGun and streamReadBool(streamId) then
        spec.airSupplyPendingId = NetworkUtil.readNodeObjectId(streamId)
        self:raiseActive()
    end
end

function M:onWriteUpdateStream(streamId, connection, dirtyMask)
    if connection:getIsServer() then
        return
    end

    local spec = ensureSpec(self)
    if streamWriteBool(streamId, spec.dirtyFlag ~= nil and bit32.btest(dirtyMask, spec.dirtyFlag)) then
        local initial = spec.greaseJoinCounts and spec.greaseJoinCounts[connection]
        local strokes, reloads = spec.greaseStrokeCount or 0, spec.greaseReloadCount or 0
        if initial ~= nil then
            strokes = (strokes - initial.strokes) % 256
            reloads = (reloads - initial.reloads) % 256
        end
        streamWriteUIntN(streamId, strokes, 8)
        streamWriteFloat32(streamId, spec.greaseLevel or 0)
        streamWriteUIntN(streamId, reloads, 8)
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
        if spec.isMobileChargerCables and spec.actionNoticeText ~= nil then
            ADS_Hud.setHandActionHint(spec.actionNoticeText, ADS_Hud.TOOL_WARNING_ICON, ADS_Hud.TOOL_WARNING_COLOR)
        else
            ADS_Hud.setHandActionHint(spec.actionNoticeText, spec.actionHintIcon)
        end
    end
    if ADS_Hud ~= nil and ADS_Hud.showHandActionContext ~= nil then
        ADS_Hud.showHandActionContext(spec.actionHintText, spec.actionHintIcon, InputAction.ACTIVATE_HANDTOOL,
            spec.actionContextText or spec.activateText, nil, spec.actionTargetName)
    end
end

-- ==========================================================
--                          CLEANUP
-- ==========================================================

function M:onDelete()
    local spec = ensureSpec(self)
    if spec.toolKind == "airBlower" and self.isServer and ADS_Electricity then
        ADS_Electricity.setLoad(getAirCompressor(self), 0)
    end
    connectedPowerTools[self] = nil
    resetAirBlowerHose(spec)
    if ADS_MobileCharger ~= nil then ADS_MobileCharger.onCableStateChanged(self, true) end
    removeJumperRopes(spec)
    if spec.toolKind == "greaseGun" then
        if self.isServer then M.setGreaseGunActiveServer(self, false) end
        stopGreaseUse(self)
        spec.greaseUse = nil
        spec.greaseJoinCounts = nil
    end
    resetGreaseGunAnimation(self)
    cancelReload(self, false)

    if self.isServer and spec.isMobileChargerCables and spec.connectedVehicleA ~= nil then
        ADS_Electrical.clearMobileChargerConnection(spec.connectedVehicleA, getMobileChargerSource(self))
        spec.connectedVehicleA = nil
    elseif self.isServer and hasConnectedJumperPair(spec)
        and areVehiclesExternallyConnected(spec.connectedVehicleA, spec.connectedVehicleB) then
        spec.connectedVehicleA:clearExternalPowerConnection(spec.connectedVehicleB)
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
    if spec.blowOutDust ~= nil then
        ADS_ExhaustPuffs.releasePuffLayer(spec.blowOutDust)
        spec.blowOutDust = nil
    end
    if spec.filterDust ~= nil then
        ADS_ExhaustPuffs.releasePuffLayer(spec.filterDust)
        spec.filterDust = nil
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
    SpecializationUtil.registerFunction(handTool, "setGreaseGunActiveServer", M.setGreaseGunActiveServer)
    SpecializationUtil.registerFunction(handTool, "applyGreaseUseState", M.applyGreaseUseState)
    SpecializationUtil.registerFunction(handTool, "reloadGreaseServer", M.reloadGreaseServer)
    SpecializationUtil.registerFunction(handTool, "applyGreaseReloadResult", M.applyGreaseReloadResult)
    SpecializationUtil.registerFunction(handTool, "handleJumperCablesActionServer", M.handleJumperCablesActionServer)
    SpecializationUtil.registerFunction(handTool, "shouldDeferJumperRelease", M.shouldDeferJumperRelease)
    SpecializationUtil.registerFunction(handTool, "applyJumperCablesState", M.applyJumperCablesState)
    SpecializationUtil.registerFunction(handTool, "handleAirSupplyRequestServer", M.handleAirSupplyRequestServer)
    SpecializationUtil.registerFunction(handTool, "applyAirSupplyState", M.applyAirSupplyState)
    SpecializationUtil.registerFunction(handTool, "showAirSupplyRefusal", M.showAirSupplyRefusal)
end

function M.registerOverwrittenFunctions(handTool)
    SpecializationUtil.registerOverwrittenFunction(handTool, "setHolder", M.setHolder)
end

--- Use the case's sounds for completed transfers between the local player
--- and the tool's own dock, including server-initiated holder changes.
function M.setTetheredToolHolder(handTool, superFunc, holder, ...)
    local tether = handTool.spec_tethered
    local dock = tether ~= nil and tether.attachedHolder or nil
    local player = g_localPlayer
    if ADS_Audio == nil or not handTool.isClient or player == nil or dock == nil then
        return superFunc(handTool, holder, ...)
    end

    local wasDocked = dock:getHandTool() == handTool
    local wasCarried = handTool:getCarryingPlayer() == player
    local result = superFunc(handTool, holder, ...)
    local isDocked = dock:getHandTool() == handTool
    local isCarried = handTool:getCarryingPlayer() == player

    if wasDocked and not isDocked and not wasCarried and isCarried then
        ADS_Audio.play2D("ui.toolCase.take")
    elseif wasCarried and not isCarried and not wasDocked and isDocked then
        ADS_Audio.play2D("ui.toolCase.return")
    end
    return result
end

function M:setHolder(superFunc, holder, ...)
    local spec = ensureSpec(self)
    if spec.isMobileChargerCables and spec.connectedVehicleA ~= nil
        and holder ~= nil and self.spec_tethered ~= nil and holder ~= self.spec_tethered.attachedHolder then
        return
    end
    local result = M.setTetheredToolHolder(self, superFunc, holder, ...)
    local tether = self.spec_tethered
    local attachedHolder = tether ~= nil and tether.attachedHolder or nil
    if spec.airHoseEnd ~= nil and attachedHolder ~= nil and attachedHolder:getHandTool() == self then
        resetAirBlowerHose(spec)
    end
    return result
end

function M.registerEventListeners(handTool)
    SpecializationUtil.registerEventListener(handTool, "onLoad", M)
    SpecializationUtil.registerEventListener(handTool, "onPostLoad", M)
    SpecializationUtil.registerEventListener(handTool, "onRegistered", M)
    SpecializationUtil.registerEventListener(handTool, "onDelete", M)
    SpecializationUtil.registerEventListener(handTool, "onUpdate", M)
    SpecializationUtil.registerEventListener(handTool, "onDraw", M)
    SpecializationUtil.registerEventListener(handTool, "onHeldStart", M)
    SpecializationUtil.registerEventListener(handTool, "onHeldEnd", M)
    SpecializationUtil.registerEventListener(handTool, "onRegisterActionEvents", M)
    SpecializationUtil.registerEventListener(handTool, "onWriteUpdateStream", M)
    SpecializationUtil.registerEventListener(handTool, "onReadUpdateStream", M)
    SpecializationUtil.registerEventListener(handTool, "onWriteStream", M)
    SpecializationUtil.registerEventListener(handTool, "onReadStream", M)
end

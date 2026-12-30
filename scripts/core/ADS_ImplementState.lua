-- ==========================================================
--                  ADS IMPLEMENT STATE
-- ==========================================================
-- Owns capability detection, hitch context, hydraulic latches,
-- operating state sampling, and root inactivity checks for
-- non-motorized implements. Working bearing detection shares its physical
-- nodes with the grease marker and stays independent of the current pose.
-- Soil-contact transitions queue entry shocks; lifting or a long contact
-- loss rearms them, while brief gaps leave the current entry consumed.
-- Seed drills combine independent metering, delivery and soil preparation profiles.
-- Combined tools keep their soil profile and add only the purchased sowing hardware.
-- Catalogued front hoppers have no sowing area. Their meter follows material
-- consumption and their optional packer follows wheel contact independently.
-- The model identifies the hopper before the configured drive is available.
-- Stone events on drills still drive warnings. Wear uses the sampled distance
-- in the server factor frame, independently of event cooldown and re-entry.
-- Marker contact cannot engage the seed bar. Its ground-driven meter may rotate dry,
-- while powered meters and distribution require the native seed supply or AI purchases.
-- Chain oiling uses the same drive activity as oil loss and component wear.
-- Mowers retain their own service identity on every hitch. Their active
-- load comes from successful native cuts, never from soil engagement.
-- Uncatalogued grain headers can identify drapers by the reel and paired feed belts.
-- Header activity separates native drive rotation from confirmed crop processing.
-- Trailer transport is a frame load, with no harvesting or hydraulic demand.
-- A dynamic mount supplies transport speed and a vibration source only.
-- The trailer and its tractor never enter the header's working hitch context.
-- Tractor front loaders are identified by their own couplings and driven tools.
-- Their component state belongs to the loader, independently of its carrier.
-- Their driven tools also supply the grease activity and boom pivot position.

ADS_ImplementState = ADS_ImplementState or {}
local M = ADS_ImplementState

-- ==========================================================
--                         CONSTANTS
-- ==========================================================

M.OPERATING_MODES = {
    WORK_CONTACT = "WORK_CONTACT",
    HYDRAULIC_MOTION = "HYDRAULIC_MOTION",
    TRANSPORT = "TRANSPORT",
    STATIC = "STATIC"
}

M.WEAR_MODES = {
    ACTIVE = "active",
    IDLE = "idle",
    PASSIVE = "passive"
}

M.TILLAGE_DEPTH_MODES = {
    NONE = "none",
    SHALLOW = "shallow",
    DEEP = "deep",
    PLOW = "plow",
    SUBSOILER = "subsoiler"
}

M.TILLAGE_PROFILES = {
    NONE = "none",
    PLOW = "plow",
    SUBSOILER = "subsoiler",
    DISC_HARROW = "discHarrow",
    CULTIVATOR = "cultivator",
    ROLLER = "roller"
}

local cachedGroundTypeSource
local cachedGroundTypeNames

-- ==========================================================
--                         HELPERS
-- ==========================================================

--- Single source of truth for implement profiles currently simulated by ADS.
--- Extend this check when adding new implement categories (trailers,
--- sprayers, balers, etc.) in future releases.
function M.isSupportedImplementProfile(capabilities)
    return capabilities ~= nil
        and (capabilities.header ~= nil or capabilities.mower ~= nil or capabilities.seeding ~= nil or (capabilities.tillageProfile ~= nil
            and capabilities.tillageProfile ~= M.TILLAGE_PROFILES.NONE))
end

function M.isSupportedImplement(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystemImplement or nil
    local capabilities = spec ~= nil and spec.implementCapabilities or nil
    return capabilities ~= nil and not vehicle.isDeleted and not spec.isExcludedByPlayer
        and M.isSupportedImplementProfile(capabilities)
end

function M.isSupportedTillageImplement(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystemImplement or nil
    local capabilities = spec ~= nil and spec.implementCapabilities or nil
    return capabilities ~= nil and not vehicle.isDeleted and not spec.isExcludedByPlayer
        and capabilities.tillageProfile ~= nil and capabilities.tillageProfile ~= M.TILLAGE_PROFILES.NONE
end

function M.isTractorFrontLoader(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystemImplement or nil
    local capabilities = spec ~= nil and spec.implementCapabilities or nil
    return capabilities ~= nil and capabilities.isTractorFrontLoader == true and not vehicle.isDeleted
end

function M.isSupportedFrontLoader(vehicle)
    return M.isTractorFrontLoader(vehicle) and not vehicle.spec_AdvancedDamageSystemImplement.isExcludedByPlayer
end

function M.isMountedFrontLoader(vehicle)
    return M.isTractorFrontLoader(vehicle) and vehicle.getAttacherVehicle ~= nil
        and vehicle:getAttacherVehicle() ~= nil
end

function M.isDetachedFrontLoader(vehicle)
    return M.isSupportedFrontLoader(vehicle) and not M.isMountedFrontLoader(vehicle)
end

-- Mounted headers and front loaders use their host's service menu. A header
-- carried by a trailer still has its own service interactions.
function M.isStandaloneServiceImplement(vehicle)
    if M.isTractorFrontLoader(vehicle) then return M.isDetachedFrontLoader(vehicle) end
    return M.isSupportedImplement(vehicle)
        and (ADS_Headers == nil or ADS_Headers.getProfile(vehicle) == nil or ADS_Headers.getCombine(vehicle) == nil)
end

function M.getAttachedFrontLoader(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_attacherJoints or nil
    local bracketType = AttacherJoints ~= nil and AttacherJoints.JOINTTYPE_ATTACHABLEFRONTLOADER or nil
    if spec == nil or bracketType == nil or vehicle.isDeleted or vehicle.spec_AdvancedDamageSystem == nil
        or (vehicle.getIsADSExcluded ~= nil and vehicle:getIsADSExcluded()) then
        return nil
    end

    local joints = spec.attacherJoints or {}
    for _, entry in ipairs(spec.attachedImplements or {}) do
        local joint = joints[entry.jointDescIndex]
        local loader = entry.object
        if joint ~= nil and joint.jointType == bracketType and M.isSupportedFrontLoader(loader) then
            return loader
        end
    end
    return nil
end

function M.getSimulationTime()
    return (g_currentMission ~= nil and g_currentMission.time) or g_time or 0
end

local function getImplementConfig()
    return ADS_Config ~= nil and ADS_Config.IMPLEMENT or nil
end

local function getMovingSpeedThreshold()
    local config = getImplementConfig()
    return tonumber(config ~= nil and config.MOVING_SPEED_THRESHOLD or nil) or 0.5
end

local function getWorkProcessingWindowMs()
    local config = getImplementConfig()
    return tonumber(config ~= nil and config.WORK_PROCESSING_WINDOW_MS or nil) or 350
end

local function getHydraulicEventWindowMs()
    local config = getImplementConfig()
    return tonumber(config ~= nil and config.HYDRAULIC_EVENT_WINDOW_MS or nil) or 450
end

local function sanitizeFiniteNumber(value, defaultValue)
    local result = tonumber(value)
    if result == nil or result ~= result or result == math.huge or result == -math.huge then
        return tonumber(defaultValue) or 0
    end
    return result
end

local function getFieldGroundTypeNames()
    if FieldGroundType == nil then
        return nil
    end
    if cachedGroundTypeSource ~= FieldGroundType or cachedGroundTypeNames == nil then
        local names = {}
        for key, value in pairs(FieldGroundType) do
            if type(key) == "string" and type(value) == "number" then
                names[value] = key
            end
        end
        cachedGroundTypeSource = FieldGroundType
        cachedGroundTypeNames = names
    end
    return cachedGroundTypeNames
end

local function getGroundTypeName(groundType)
    local numericType = math.floor(sanitizeFiniteNumber(groundType, 0))
    if numericType <= 0 then
        return "NONE"
    end
    local names = getFieldGroundTypeNames()
    if names ~= nil and names[numericType] ~= nil then
        return names[numericType]
    end
    return tostring(numericType)
end

local function isValidNode(node)
    return node ~= nil and node ~= 0
end

local function resolveDirectionNode(vehicle)
    if vehicle == nil then
        return nil
    end
    if vehicle.spec_plow ~= nil and isValidNode(vehicle.spec_plow.directionNode) then
        return vehicle.spec_plow.directionNode
    end
    if vehicle.spec_cultivator ~= nil and isValidNode(vehicle.spec_cultivator.directionNode) then
        return vehicle.spec_cultivator.directionNode
    end
    if vehicle.spec_roller ~= nil and isValidNode(vehicle.spec_roller.directionNode) then
        return vehicle.spec_roller.directionNode
    end
    if vehicle.components ~= nil and vehicle.components[1] ~= nil and isValidNode(vehicle.components[1].node) then
        return vehicle.components[1].node
    end
    if isValidNode(vehicle.rootNode) then
        return vehicle.rootNode
    end
    return nil
end

M.getDirectionNode = resolveDirectionNode

local function sampleGroundTypeAtPos(x, y, z)
    if x == nil or y == nil or z == nil then
        return 0
    end

    if FSDensityMapUtil ~= nil and FSDensityMapUtil.getFieldDataAtWorldPosition ~= nil then
        local _, _, rawGroundType = FSDensityMapUtil.getFieldDataAtWorldPosition(x, y, z)
        local groundType = math.floor(sanitizeFiniteNumber(rawGroundType, 0))
        if groundType > 0 then
            return groundType
        end
    end

    local mission = g_currentMission
    if mission ~= nil and mission.fieldGroundSystem ~= nil
        and mission.fieldGroundSystem.getDensityMapData ~= nil
        and FieldDensityMap ~= nil and FieldDensityMap.GROUND_TYPE ~= nil
        and getDensityAtWorldPos ~= nil then
        local mapId, firstCh, numCh = mission.fieldGroundSystem:getDensityMapData(FieldDensityMap.GROUND_TYPE)
        if mapId ~= nil and mapId ~= 0 then
            firstCh = sanitizeFiniteNumber(firstCh, 0)
            numCh = math.max(math.floor(sanitizeFiniteNumber(numCh, 4)), 1)
            local bits = sanitizeFiniteNumber(getDensityAtWorldPos(mapId, x, y, z), 0)
            local value = math.floor(bits / (2 ^ firstCh)) % (2 ^ numCh)
            if FieldGroundType ~= nil and FieldGroundType.getTypeByValue ~= nil then
                return math.floor(sanitizeFiniteNumber(FieldGroundType.getTypeByValue(value), 0))
            end
            return math.floor(value)
        end
    end

    return 0
end

-- ==========================================================
--                       STATE LIFECYCLE
-- ==========================================================

function M.initializeState(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystemImplement or nil
    if spec == nil then
        return
    end

    spec.lastHydraulicMotionTime = nil
    spec.headerLastHarvestTime, spec.headerLastHarvestLoad = nil, nil
    spec.lastHydraulicMotionSource = nil
    spec.lastFoldAnimTime = nil
    spec.lastHeadingYaw = nil
    spec.lastHeadingSampleTime = nil
    spec.wasInWorkContact = false
    spec.lastWorkContactTime = nil
    spec.sawLiftedSinceContact = true
    spec.wasOnStone = false
    spec.lastStoneHitTime = nil
    spec.stoneContactDistanceM = 0
    spec.lastStoneSampleTime = nil
    spec.stoneSamplePhaseM = nil
    spec.hitchContext = {
        rootVehicle = nil,
        isAttached = false,
        isLowered = false,
        workAreaActive = false
    }
    spec.operatingState = {
        operatingMode = M.OPERATING_MODES.STATIC,
        componentWearMode = M.WEAR_MODES.PASSIVE,
        speedKmh = 0,
        isMoving = false,
        hasWorkContact = false,
        workContactSource = nil,
        isOnField = false,
        isOnFieldSoil = false,
        hasHardSurfaceContact = false,
        surfaceType = "none",
        hasHydraulicMotion = false,
        hydraulicMotionSource = nil,
        rawSpeedLimitKmh = 0,
        speedRatio = 0,
        tillageDepthMode = M.TILLAGE_DEPTH_MODES.NONE,
        maxForce = 0,
        powerMultiplier = 0,
        rawPowerMultiplier = 0,
        effectiveDraftForce = 0,
        rawDraftForce = 0,
        groundType = 0,
        groundTypeName = "NONE",
        groundWetness = 0,
        ambientTemperature = nil,
        stoneLevel = 0,
        stoneMask = false,
        stonesEnabled = false,
        yawRateDegPerSec = 0,
        signedYawRateDegPerSec = 0,
        turnCurvatureDegPerM = 0,
        turnRadiusM = 0,
        workAreaOffsetX = 0,
        turnDirectionRelation = "sym",
        isPtoActive = false,
        lastEntrySpeedKmh = 0
    }
    spec.implementCapabilities = {
        hasWorkAreas = false,
        hasFoldable = false,
        hasOwnWheels = false,
        hasPtoInput = false,
        hasHydraulicLines = false,
        hasHydraulicCylinders = false,
        isTrailed = false,
        hasSoilTools = false,
        isStonePicker = false,
        isTractorFrontLoader = false,
        tillageProfile = M.TILLAGE_PROFILES.NONE,
        hasRotatingSoilBearings = false,
        hasJointLubrication = false,
        hasTransportChassis = false
    }
end

function M.resetOperatingState(spec)
    if spec == nil then
        return
    end

    spec.lastHydraulicMotionTime = nil
    spec.headerTransportRoot = nil
    spec.headerLastHarvestTime, spec.headerLastHarvestLoad = nil, nil
    spec.lastHydraulicMotionSource = nil
    spec.lastHeadingYaw = nil
    spec.lastHeadingSampleTime = nil
    spec.wasInWorkContact = false
    spec.lastWorkContactTime = nil
    spec.sawLiftedSinceContact = true
    spec.wasOnStone = false
    spec.lastStoneHitTime = nil
    spec.stoneContactDistanceM = 0
    spec.lastStoneSampleTime = nil
    spec.stoneSamplePhaseM = nil
    if spec.operatingState ~= nil then
        local state = spec.operatingState
        state.operatingMode = M.OPERATING_MODES.STATIC
        state.componentWearMode = M.WEAR_MODES.PASSIVE
        state.speedKmh = 0
        state.isMoving = false
        state.hasWorkContact = false
        state.sowingAreaActive, state.seedSupplyActive = nil, nil
        state.hopperFillLevel, state.hopperMeterActive = nil, false
        state.workContactSource = nil
        state.isOnField = false
        state.isOnFieldSoil = false
        state.hasHardSurfaceContact = false
        state.surfaceType = "none"
        state.hasHydraulicMotion = false
        state.headerDriveActive, state.headerHarvestLoad, state.headerHydraulicMotion = false, 0, 0
        state.headerTransportActive = false
        state.mowerDriveActive, state.mowerLoad = false, 0
        state.hydraulicMotionSource = nil
        state.rawSpeedLimitKmh = 0
        state.speedRatio = 0
        state.tillageDepthMode = M.TILLAGE_DEPTH_MODES.NONE
        state.maxForce = 0
        state.powerMultiplier = 0
        state.rawPowerMultiplier = 0
        state.effectiveDraftForce = 0
        state.rawDraftForce = 0
        state.groundType = 0
        state.groundTypeName = "NONE"
        state.groundWetness = 0
        state.ambientTemperature = nil
        state.stoneWeight = nil
        state.stoneLevel = 0
        state.stoneMask = false
        state.stonesEnabled = false
        state.yawRateDegPerSec = 0
        state.signedYawRateDegPerSec = 0
        state.turnCurvatureDegPerM = 0
        state.turnRadiusM = 0
        state.workAreaOffsetX = 0
        state.turnDirectionRelation = "sym"
        state.isPtoActive = false
        state.lastEntrySpeedKmh = 0
    end
end

function M.resetHitchContext(spec)
    if spec == nil then
        return
    end

    if spec.hitchContext ~= nil then
        local context = spec.hitchContext
        context.rootVehicle = nil
        context.isAttached = false
        context.isLowered = false
        context.workAreaActive = false
    end

    M.resetOperatingState(spec)
end

-- ==========================================================
--                    CAPABILITY DETECTION
-- ==========================================================

local function isTrailedJoint(joint, hasOwnWheels)
    if joint == nil or AttacherJoints == nil then
        return false
    end

    local jointType = joint.jointType
    if jointType == nil then
        return false
    end

    if (AttacherJoints.JOINTTYPE_TRAILER ~= nil and jointType == AttacherJoints.JOINTTYPE_TRAILER)
        or (AttacherJoints.JOINTTYPE_TRAILERLOW ~= nil and jointType == AttacherJoints.JOINTTYPE_TRAILERLOW)
        or (AttacherJoints.JOINTTYPE_TRAILERCAR ~= nil and jointType == AttacherJoints.JOINTTYPE_TRAILERCAR)
        or (AttacherJoints.JOINTTYPE_SEMITRAILER ~= nil and jointType == AttacherJoints.JOINTTYPE_SEMITRAILER)
        or (AttacherJoints.JOINTTYPE_SEMITRAILERHOOK ~= nil and jointType == AttacherJoints.JOINTTYPE_SEMITRAILERHOOK)
        or (AttacherJoints.JOINTTYPE_SEMITRAILERCAR ~= nil and jointType == AttacherJoints.JOINTTYPE_SEMITRAILERCAR) then
        return true
    end

    return AttacherJoints.JOINTTYPE_IMPLEMENT ~= nil
        and jointType == AttacherJoints.JOINTTYPE_IMPLEMENT
        and joint.topReferenceNode == nil
        and hasOwnWheels == true
end

local function hasTrailedJoint(attachable, hasOwnWheels)
    if attachable == nil or AttacherJoints == nil then
        return false
    end

    if isTrailedJoint(attachable.attacherJoint, hasOwnWheels) then
        return true
    end

    -- A detached implement has no active joint; inspect its configured inputs.
    if attachable.inputAttacherJoints ~= nil then
        for _, joint in ipairs(attachable.inputAttacherJoints) do
            if isTrailedJoint(joint, hasOwnWheels) then
                return true
            end
        end
    end

    return false
end

local function getVehicleStoreMetadata(vehicle)
    if vehicle == nil then
        return "", "", ""
    end

    local storeItem = ADS_VehicleProfile ~= nil
        and ADS_VehicleProfile.getVehicleStoreItem ~= nil
        and ADS_VehicleProfile.getVehicleStoreItem(vehicle)
        or nil
    if storeItem == nil and g_storeManager ~= nil and g_storeManager.getItemByXMLFilename ~= nil and vehicle.configFileName ~= nil then
        storeItem = g_storeManager:getItemByXMLFilename(vehicle.configFileName)
    end

    local category = storeItem ~= nil and storeItem.categoryName ~= nil and string.upper(tostring(storeItem.categoryName)) or ""
    local typeName = vehicle.typeName ~= nil and string.lower(tostring(vehicle.typeName)) or ""
    local configName = vehicle.configFileName ~= nil and string.lower(tostring(vehicle.configFileName)) or ""
    return category, typeName, configName, storeItem
end

local function getFrontLoaderTools(vehicle)
    local bracketType = AttacherJoints ~= nil and AttacherJoints.JOINTTYPE_ATTACHABLEFRONTLOADER or nil
    local attachable = vehicle.spec_attachable
    local attacher = vehicle.spec_attacherJoints
    local cylindered = vehicle.spec_cylindered
    if vehicle.spec_motorized ~= nil or bracketType == nil
        or attachable == nil or attacher == nil or cylindered == nil then
        return nil
    end

    local hasBracketInput = false
    for _, joint in ipairs(attachable.inputAttacherJoints or {}) do
        if joint.jointType == bracketType then
            hasBracketInput = true
            break
        end
    end
    if not hasBracketInput then return nil end

    -- Tool carriers can use a mod-defined joint type (e.g. MX instead of Euro).
    -- Use the loaded configuration and look for loader controls or a drive linked to its output.
    local toolJoints = {}
    for _, joint in ipairs(attacher.attacherJoints or {}) do
        if joint.jointType ~= nil and joint.jointType ~= bracketType then
            toolJoints[joint] = true
        end
    end
    if next(toolJoints) == nil then return nil end

    local tools, pivotTool = {}, nil
    for _, tool in ipairs(cylindered.movingTools or {}) do
        if tool.rotSpeed ~= nil or tool.transSpeed ~= nil or tool.animSpeed ~= nil then
            local isArm = tool.axis == "AXIS_FRONTLOADER_ARM" or tool.axisActionIcon == "FRONTLOADER_ARM_ROTATE"
            local drivesCarrier = isArm or tool.axis == "AXIS_FRONTLOADER_TOOL"
            for _, joint in ipairs(tool.attacherJoints or {}) do
                if toolJoints[joint] then
                    drivesCarrier = true
                    break
                end
            end
            if drivesCarrier then
                tools[tool] = true
                if pivotTool == nil or isArm then pivotTool = tool end
            end
        end
    end
    return pivotTool ~= nil and tools or nil, pivotTool
end

local function detectTillageProfile(vehicle, hasRollerWorkArea)
    if vehicle == nil then
        return M.TILLAGE_PROFILES.NONE
    end

    local category, typeName, configName = getVehicleStoreMetadata(vehicle)

    -- Direct planting alone does not establish a separate tillage tool.
    if vehicle.spec_sowingMachine ~= nil or vehicle.spec_planter ~= nil
        or category == "SEEDERS" or category == "SEEDER"
        or category == "PLANTERS" or category == "PLANTER" then
        return M.TILLAGE_PROFILES.NONE
    end

    -- Rollers (cambridge/cultipacker/grass rollers) are checked before generic soil tools
    -- when spec_roller or ROLLER category is present without primary plow/cultivator specs.
    if vehicle.spec_roller ~= nil or hasRollerWorkArea == true or category == "ROLLERS" or category == "ROLLER" then
        if vehicle.spec_plow == nil and vehicle.spec_cultivator == nil and vehicle.spec_powerHarrow == nil then
            return M.TILLAGE_PROFILES.ROLLER
        end
    end

    -- Check plow before cultivator so PlowPacker classifies as plow.
    if vehicle.spec_plow ~= nil or category == "PLOWS" or category == "PLOW" then
        return M.TILLAGE_PROFILES.PLOW
    end

    local cultivator = vehicle.spec_cultivator
    if (cultivator ~= nil and cultivator.isSubsoiler == true)
        or category == "SUBSOILERS" or category == "SUBSOILER"
        or typeName:find("subsoiler", 1, true) ~= nil then
        return M.TILLAGE_PROFILES.SUBSOILER
    end

    if category == "DISCHARROWS" or category == "DISCHARROW"
        or typeName:find("discharrow", 1, true) ~= nil
        or configName:find("discharrow", 1, true) ~= nil
        or configName:find("terradisc", 1, true) ~= nil
        or configName:find("rubin", 1, true) ~= nil
        or configName:find("carrier", 1, true) ~= nil
        or configName:find("catros", 1, true) ~= nil then
        if cultivator ~= nil or vehicle.spec_workArea ~= nil then
            return M.TILLAGE_PROFILES.DISC_HARROW
        end
    end

    if cultivator ~= nil
        or vehicle.spec_powerHarrow ~= nil
        or vehicle.spec_ridgeFormer ~= nil
        or vehicle.spec_weeder ~= nil
        or category == "CULTIVATORS"
        or category == "POWERHARROWS"
        or category == "SPADERS"
        or category == "WEEDERS" then
        if category == "" and cultivator ~= nil and cultivator.useDeepMode == false
            and (typeName:find("disc", 1, true) ~= nil or configName:find("disc", 1, true) ~= nil) then
            return M.TILLAGE_PROFILES.DISC_HARROW
        end
        return M.TILLAGE_PROFILES.CULTIVATOR
    end

    return M.TILLAGE_PROFILES.NONE
end

local function getBearingNodePriority(name, allowDiscs)
    name = name:lower()
    if name:find("roll", 1, true) or name:find("packer", 1, true) then return 2 end
    if allowDiscs and name:find("disc", 1, true) then return 1 end
    return 0
end

local function isBearingNodeValid(node)
    return isValidNode(node) and (entityExists == nil or entityExists(node))
end

local function isBearingNodeVisible(node, root)
    while isValidNode(node) and node ~= root do
        if not getVisibility(node) then return false end
        node = getParent(node)
    end
    return true
end

-- Authored grease nodes take priority. Inferred nodes are registered working
-- tools, independent of temporary visibility for component/save applicability.
-- Marker placement alone needs the visible candidates in the current pose.
function M.findBearingGreaseNode(vehicle, visibleOnly)
    local root = vehicle ~= nil and vehicle.rootNode or nil
    if not isBearingNodeValid(root) then return nil end

    local mappings = vehicle.i3dMappings or {}
    local mapping = mappings.adsGreaseToolBearings
    local authoredNode = mapping ~= nil and mapping.nodeId or nil
    if isBearingNodeValid(authoredNode) then return authoredNode, true end

    local rotating = vehicle.spec_speedRotatingParts
    local parts = rotating ~= nil and rotating.speedRotatingParts or nil
    if parts == nil or #parts == 0 then return nil end

    -- Catros disc hubs are sealed. A rear roller can still have a grease point.
    local allowDiscs = not (vehicle.configFileName or ""):lower():find("catros", 1, true)
    local priorities = {}
    for name, entry in pairs(mappings) do
        local node = entry.nodeId
        local priority = getBearingNodePriority(name, allowDiscs)
        if priority > 0 and isValidNode(node) then
            priorities[node] = math.max(priorities[node] or 0, priority)
        end
    end

    local bestNode, bestPriority = nil, 0
    for _, part in ipairs(parts) do
        local node = isBearingNodeValid(part.repr) and part.repr or part.shaderNode
        if node ~= root and isBearingNodeValid(node) then
            local priority = math.max(priorities[node] or 0, getBearingNodePriority(getName(node) or "", allowDiscs))
            -- Keep tied candidates in XML order.
            if priority > bestPriority and (not visibleOnly or isBearingNodeVisible(node, root)) then
                bestNode, bestPriority = node, priority
            end
        end
    end
    return bestNode
end

-- Optional seeding kits use the host tool's soil components and impact rules.
function M.hasSeedRowUnits(capabilities)
    local seeding = capabilities and capabilities.seeding
    return seeding ~= nil and not seeding.isFrontHopper and not seeding.isCombined
end

function M.hasMechanicalSeedMeterDrive(capabilities)
    local seeding = capabilities ~= nil and capabilities.seeding or nil
    return seeding ~= nil and seeding.meterDrive == "mechanical"
end

function M.isFrontHopperModel(vehicle)
    return vehicle.spec_fillUnit ~= nil and vehicle.spec_AdvancedDamageSystem == nil
        and ADS_VehicleProfile ~= nil and ADS_VehicleProfile.getCatalogValue ~= nil
        and ADS_VehicleProfile.getCatalogValue(vehicle, "seeding.isFrontHopper") == true
end

function M.isSowingWorkArea(area)
    return area.functionName == "processSowingMachineArea"
        or (WorkAreaType ~= nil and WorkAreaType.SOWINGMACHINE ~= nil and area.type == WorkAreaType.SOWINGMACHINE)
end

local function isSowingEnabled(vehicle, sowing, params)
    return params ~= nil and params.isActive == true and params.canFruitBePlanted == true
        and (not sowing.needsActivation or vehicle.getIsTurnedOn == nil or vehicle:getIsTurnedOn())
end

local function helperBuysSeeds(vehicle)
    local info = g_currentMission and g_currentMission.missionInfo
    return info ~= nil and info.helperBuySeeds == true and vehicle.getIsAIActive ~= nil and vehicle:getIsAIActive()
end

-- AI and fault warnings query the selected operation even before ground contact.
function M.isCombinedSowingActive(vehicle)
    local sowing = vehicle.spec_sowingMachine
    local params = sowing and sowing.workAreaParameters
    return isSowingEnabled(vehicle, sowing, params) and (params.seedsVehicle ~= nil or helperBuysSeeds(vehicle))
end

local function hasSeedSupply(vehicle)
    local sowing = vehicle.spec_sowingMachine
    local params = sowing and sowing.workAreaParameters
    -- Custom planters without native material selection retain their activation rule.
    if params == nil then return true end
    if not isSowingEnabled(vehicle, sowing, params)
        or (sowing.waterSeeding and not vehicle.isInWater) or (not sowing.waterSeeding and vehicle.isInWater) then
        return false
    end
    if helperBuysSeeds(vehicle) then return true end
    local source = params.seedsVehicle
    if source == nil then return false end
    -- The last native selection can outlive a detach or the final fill-unit debit.
    if source.isDeleted or (source ~= vehicle and source.rootVehicle ~= vehicle.rootVehicle) then return false end
    if source == vehicle and sowing.consumableName ~= nil and vehicle.getConsumableIsAvailable ~= nil then
        return vehicle:getConsumableIsAvailable(sowing.consumableName)
    end
    local index = params.seedsVehicleFillUnitIndex
    if index == nil then return true end
    if source ~= vehicle and sowing.seedFillType ~= nil and source.getFillUnitFillType ~= nil
        and source:getFillUnitFillType(index) ~= sowing.seedFillType then return false end
    return source.getFillUnitFillLevel == nil or (source:getFillUnitFillLevel(index) or 0) > 0
end

local function isSowingDeliveryRunning(vehicle, state, mechanical)
    if state == nil or not state.hasWorkContact or state.sowingAreaActive == false or (state.speedRatio or 0) <= 0 then
        return false
    end
    local sowing = vehicle.spec_sowingMachine
    if sowing and sowing.needsActivation and (not vehicle.getIsTurnedOn or not vehicle:getIsTurnedOn()) then
        return false
    end
    if mechanical then return true end
    if state.seedSupplyActive ~= nil then return state.seedSupplyActive end
    return hasSeedSupply(vehicle)
end

function M.isSeedMeterActive(vehicle, state)
    local spec = vehicle.spec_AdvancedDamageSystemImplement
    local caps = spec ~= nil and spec.implementCapabilities or nil
    local seeding = caps ~= nil and caps.seeding or nil
    if seeding == nil or seeding.meterDrive == "none" then return false end
    if seeding.isFrontHopper then return state ~= nil and state.hopperMeterActive == true end
    return isSowingDeliveryRunning(vehicle, state, seeding.meterDrive == "mechanical")
end

function M.isSeedDistributionActive(vehicle, state)
    local spec = vehicle.spec_AdvancedDamageSystemImplement
    local caps = spec ~= nil and spec.implementCapabilities or nil
    local seeding = caps ~= nil and caps.seeding or nil
    return seeding ~= nil and not seeding.isFrontHopper and seeding.delivery == "pneumatic"
        and isSowingDeliveryRunning(vehicle, state, false)
end

function M.isMechanicalSeedMeterDriveActive(vehicle, state)
    local spec = vehicle.spec_AdvancedDamageSystemImplement
    return M.hasMechanicalSeedMeterDrive(spec ~= nil and spec.implementCapabilities or nil)
        and M.isSeedMeterActive(vehicle, state)
end

function M.isSeedFanActive(vehicle, state)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystemImplement or nil
    local caps = spec ~= nil and spec.implementCapabilities or nil
    local seeding = caps ~= nil and caps.seeding or nil
    local hitch = spec ~= nil and spec.hitchContext or nil
    if state == nil or hitch == nil or hitch.isAttached ~= true
        or seeding == nil or seeding.fanDrive == nil or seeding.fanDrive == "none" then
        return false
    end
    local root = hitch.rootVehicle
    if root ~= nil and root.getIsMotorStarted ~= nil and root:getIsMotorStarted() ~= true then
        return false
    end
    local isTurnedOn = vehicle.getIsTurnedOn ~= nil and vehicle:getIsTurnedOn() == true
    if seeding.fanDrive == "hydraulic" then
        if isTurnedOn then
            return true
        end
        local sowing = vehicle.spec_sowingMachine
        return sowing ~= nil and sowing.needsActivation == false and state.hasWorkContact == true
    end
    if seeding.fanDrive == "mechanical" then
        return state.isPtoActive == true or isTurnedOn
    end
    return false
end

-- A tank category or a blower sound does not prove a powered meter. Only
-- explicitly catalogued hoppers can own seed components without a sowing area.
local function detectSeedingProfile(vehicle, hasSowingArea, resolve)
    if not hasSowingArea and M.isFrontHopperModel(vehicle) then
        local packer = ADS_VehicleProfile.getCatalogValue(vehicle, "seeding.preparation") == "roller"
        return {
            isFrontHopper = true, method = "frontHopper", delivery = "pneumatic",
            meterDrive = resolve("seeding.meterDrive", "electric", "construction"),
            fanDrive = resolve("seeding.fanDrive", "hydraulic", "construction"),
            preparation = packer and M.TILLAGE_PROFILES.ROLLER or M.TILLAGE_PROFILES.NONE
        }
    end
    local sowing = vehicle.spec_sowingMachine
    if not hasSowingArea or (sowing == nil and vehicle.spec_planter == nil)
        or vehicle.spec_AdvancedDamageSystem ~= nil then return nil end
    if sowing ~= nil and sowing.seedFillType ~= nil and FillType ~= nil and FillType.SEEDS ~= nil
        and sowing.seedFillType ~= FillType.SEEDS then return nil end

    -- Only a catalogued kit with a real sowing area can bypass the store category filter.
    local combined = sowing ~= nil and ADS_VehicleProfile ~= nil and ADS_VehicleProfile.getCatalogValue ~= nil
        and ADS_VehicleProfile.getCatalogValue(vehicle, "seeding.isCombined") == true
    if combined then
        local external = ADS_VehicleProfile.getCatalogValue(vehicle, "seeding.meterDrive") == "none"
        local usesTines = ADS_VehicleProfile.getCatalogValue(vehicle, "seeding.usesTines") == true
        return {
            isCombined = true, usesFrontHopper = external, usesTines = usesTines,
            method = usesTines and "row" or "broadcast", delivery = "pneumatic",
            meterDrive = external and "none" or resolve("seeding.meterDrive", "electric", "construction"),
            fanDrive = external and "none" or resolve("seeding.fanDrive", "hydraulic", "construction"),
            preparation = resolve("tillage.profile", ADS_VehicleProfile.getCatalogValue(vehicle, "seeding.preparation"), "construction")
        }
    end
    if vehicle.spec_weeder ~= nil then return nil end
    local category, _, _, item = getVehicleStoreMetadata(vehicle)
    if category ~= "" and category ~= "SEEDERS" and category ~= "SEEDER"
        and category ~= "PLANTERS" and category ~= "PLANTER" and category ~= "ROLLERS" then return nil end
    local planter = category == "PLANTERS" or category == "PLANTER" or vehicle.spec_planter ~= nil
    local preparation = vehicle.spec_powerHarrow ~= nil and "powerHarrow"
        or vehicle.spec_cultivator ~= nil and "cultivator"
        or vehicle.spec_roller ~= nil and "roller" or "none"
    local width = 0
    for _, area in ipairs(vehicle.spec_workArea.workAreas) do
        if M.isSowingWorkArea(area) then width = width + (tonumber(area.workWidth) or 0) end
    end
    local ratedWidth = item and item.specs and tonumber(item.specs.workingWidth)
    if ratedWidth and ratedWidth > 0 then width = ratedWidth end
    local delivery = resolve("seeding.delivery", "gravity", "default")
    local meterDrive = resolve("seeding.meterDrive", nil, "default")
    local fanDrive = resolve("seeding.fanDrive", nil, "default")
    if meterDrive == nil and fanDrive == nil and delivery == "gravity"
        and ADS_Hydraulic ~= nil and ADS_Hydraulic.getSeederXmlMotorFlow ~= nil
        and ADS_Hydraulic.getSeederXmlMotorFlow(vehicle) ~= nil then
        -- Existing mods can specify only motorFlowLpm. On a gravity drill
        -- the meter is the only drive, unless a profile explicitly says otherwise.
        meterDrive = resolve("seeding.meterDrive", "hydraulic", "xml")
    end
    return {
        width = width,
        method = resolve("seeding.method", planter and "precision" or "row", "construction"),
        delivery = delivery,
        meterDrive = meterDrive or resolve("seeding.meterDrive", "mechanical", "default"),
        fanDrive = fanDrive or resolve("seeding.fanDrive", delivery == "pneumatic" and "hydraulic" or "none", "default"),
        opener = resolve("seeding.opener", "disc", "default"),
        preparation = resolve("seeding.preparation", preparation, "construction")
    }
end

local HEADER_WORK_COMPONENTS = {
    auger = "headerKnife", draper = "headerKnife", corn = "headerCorn",
    sunflower = "headerKnife", sorghum = "headerDiscs", rotary = "headerDiscs",
    pickup = "headerPickup", disc = "headerBar", poplar = "headerSaws"
}

local function getNativeHeaderJoint(vehicle)
    if AttacherJoints == nil then return nil end
    local attachable = vehicle.spec_attachable
    for _, joint in ipairs(attachable ~= nil and attachable.inputAttacherJoints or {}) do
        if joint.jointType ~= nil and (joint.jointType == AttacherJoints.JOINTTYPE_CUTTER
            or joint.jointType == AttacherJoints.JOINTTYPE_CUTTERHARVESTER) then
            return joint.jointType
        end
    end
    return nil
end

local function detectHeaderKind(vehicle, cutter, jointType)
    if jointType == nil then return "none", false end
    for _, area in ipairs(vehicle.spec_workArea ~= nil and vehicle.spec_workArea.workAreas or {}) do
        if area.functionName == "processPickupCutterArea" then return "pickup", false end
    end
    if cutter.fillTypeConverter ~= nil then return "pickup", false end

    local hasBelt, hasReel = false, false
    local hasCenterBelt, hasMainOrSideBelt = false, false
    for id in pairs(vehicle.i3dMappings or {}) do
        local name = tostring(id):lower()
        hasBelt = hasBelt or name:find("draper", 1, true) ~= nil or name:find("conveyorbelt", 1, true) ~= nil
        hasReel = hasReel or name:find("reel", 1, true) ~= nil
        hasCenterBelt = hasCenterBelt or name == "beltcenter"
        hasMainOrSideBelt = hasMainOrSideBelt or name == "beltmain" or name == "beltsides"
    end

    local categories = vehicle.xmlFile ~= nil and vehicle.xmlFile.getValue ~= nil
        and tostring(vehicle.xmlFile:getValue("vehicle.cutter#fruitTypeCategories") or ""):lower() or ""
    local forage = jointType == AttacherJoints.JOINTTYPE_CUTTERHARVESTER
    if forage and categories:find("directcutter", 1, true) ~= nil then return "disc", false end
    if forage and categories:find("maizecutter", 1, true) ~= nil then return "rotary", false end
    if not forage and categories:find("maizeheader", 1, true) ~= nil then return "corn", false end
    local grain = categories:find("grainheader", 1, true) ~= nil
    if not forage and (grain or hasReel) then
        -- A single belt may just transmit power on an auger header.
        local pairedBelts = grain and hasReel and hasCenterBelt and hasMainOrSideBelt
        return (hasBelt or pairedBelts) and "draper" or "auger", hasReel
    end

    local fruits = cutter.fruitTypeIndices or {}
    if #fruits == 1 and g_fruitTypeManager ~= nil and g_fruitTypeManager.getFruitTypeByIndex ~= nil then
        local fruit = g_fruitTypeManager:getFruitTypeByIndex(fruits[1])
        local name = fruit ~= nil and tostring(fruit.name):lower() or ""
        if name == "poplar" and forage then return "poplar", false end
        if (name == "maize" or name == "corn") and not hasReel then return forage and "rotary" or "corn", false end
        -- A single supported crop cannot distinguish a dedicated sunflower or
        -- sorghum design from a conventional cutter with the same crop list.
    end
    return "none", false
end

local function detectHeaderProfile(vehicle, resolve)
    local cutter = vehicle.spec_cutter
    if cutter == nil or vehicle.spec_motorized ~= nil or vehicle.spec_attachable == nil then return nil end
    local detected, reel = detectHeaderKind(vehicle, cutter, getNativeHeaderJoint(vehicle))
    local kind = resolve("header.kind", detected)
    local work = HEADER_WORK_COMPONENTS[kind]
    if work == nil then return nil end
    local gearOil = resolve("header.gearOilLiters", 0)
    local hydraulicOil = resolve("header.hydraulicOilLiters", 0)
    local header = {
        kind = kind, workComponentId = work,
        gearOilLiters = gearOil > 0 and gearOil or nil,
        hydraulicOilLiters = hydraulicOil > 0 and hydraulicOil or nil,
        hydraulicOilType = resolve("header.hydraulicOilType", "hvlp"),
        hasHydraulicDrive = resolve("header.hasHydraulicDrive", reel and (kind == "auger" or kind == "draper")),
        hasOwnHydraulicDrive = resolve("header.hasOwnHydraulicDrive", hydraulicOil > 0),
        hasHydraulicFilter = resolve("header.hasHydraulicFilter", false) and hydraulicOil > 0,
        hydraulicCylindersUseOwnCircuit = resolve("header.hydraulicCylindersUseOwnCircuit", false) and hydraulicOil > 0,
        hydraulicLinesUseOwnCircuit = resolve("header.hydraulicLinesUseOwnCircuit", false) and hydraulicOil > 0,
        hasChains = resolve("header.hasChains", false),
        chainDrive = resolve("header.chainDrive", false),
        flex = resolve("header.flex", false),
        beltMonitor = resolve("header.beltMonitor", false) and kind == "draper",
        highCut = resolve("header.highCut", kind == "corn" or kind == "sorghum" or kind == "sunflower")
    }
    local rows = resolve("header.rows", 0)
    if rows > 0 then header.rows = rows end
    return header
end

function M.detectCapabilities(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystemImplement or nil
    if spec == nil or spec.implementCapabilities == nil then
        return
    end

    local capabilities = spec.implementCapabilities

    local hasWorkAreas = false
    local hasSoilWorkArea = false
    local hasStonePickerWorkArea = false
    local hasSowingArea = false
    local hasRollerWorkArea = false
    local workArea = vehicle.spec_workArea
    if workArea ~= nil and workArea.workAreas ~= nil then
        for _, area in ipairs(workArea.workAreas) do
            if WorkAreaType == nil or area.type ~= WorkAreaType.AUXILIARY then
                hasWorkAreas = true
                if WorkAreaType ~= nil then
                    if M.isSowingWorkArea(area) then
                        hasSowingArea = true
                    end
                    if (WorkAreaType.PLOW ~= nil and area.type == WorkAreaType.PLOW)
                        or (WorkAreaType.PLOW_SHARE ~= nil and area.type == WorkAreaType.PLOW_SHARE)
                        or (WorkAreaType.CULTIVATOR ~= nil and area.type == WorkAreaType.CULTIVATOR)
                        or (WorkAreaType.SOWINGMACHINE ~= nil and area.type == WorkAreaType.SOWINGMACHINE)
                        or (WorkAreaType.WEEDER ~= nil and area.type == WorkAreaType.WEEDER)
                        or (WorkAreaType.RIDGEMAKER ~= nil and area.type == WorkAreaType.RIDGEMAKER) then
                        hasSoilWorkArea = true
                    elseif WorkAreaType.ROLLER ~= nil and area.type == WorkAreaType.ROLLER then
                        hasRollerWorkArea = true
                        hasSoilWorkArea = true
                    elseif WorkAreaType.STONEPICKER ~= nil and area.type == WorkAreaType.STONEPICKER then
                        hasStonePickerWorkArea = true
                    end
                end
            end
        end
    end
    local detectedProfile = detectTillageProfile(vehicle, hasRollerWorkArea)
    local function resolveImplementFeature(path, fallback, fallbackSource)
        if ADS_VehicleProfile ~= nil and ADS_VehicleProfile.resolveFeature ~= nil then
            return ADS_VehicleProfile.resolveFeature(vehicle, path, fallback, fallbackSource or "construction")
        end
        return fallback
    end

    capabilities.hasWorkAreas = hasWorkAreas
    spec.frontLoaderTools, spec.frontLoaderPivotTool = getFrontLoaderTools(vehicle)
    capabilities.isTractorFrontLoader = spec.frontLoaderTools ~= nil
    local seeding = detectSeedingProfile(vehicle, hasSowingArea, resolveImplementFeature)
    capabilities.seeding = seeding
    if seeding ~= nil then
        -- Active harrows use the same working teeth as standalone power harrows.
        capabilities.tillageProfile = seeding.preparation == "powerHarrow"
            and M.TILLAGE_PROFILES.CULTIVATOR or seeding.preparation
    else
        capabilities.tillageProfile = detectedProfile ~= M.TILLAGE_PROFILES.NONE
            and resolveImplementFeature("tillage.profile", detectedProfile, "construction")
            or M.TILLAGE_PROFILES.NONE
    end
    local header = detectHeaderProfile(vehicle, resolveImplementFeature)
    capabilities.header = header
    local mower = header == nil and seeding == nil and vehicle.spec_mower ~= nil
        and ADS_VehicleProfile ~= nil and ADS_VehicleProfile.detectMowerProfile ~= nil
        and ADS_VehicleProfile.detectMowerProfile(vehicle) or nil
    capabilities.mower = mower
    local supported = M.isSupportedImplementProfile(capabilities)
    capabilities.hasSoilTools = vehicle.spec_plow ~= nil
        or vehicle.spec_cultivator ~= nil
        or vehicle.spec_powerHarrow ~= nil
        or vehicle.spec_roller ~= nil
        or vehicle.spec_ridgeFormer ~= nil
        or vehicle.spec_sowingMachine ~= nil
        or vehicle.spec_weeder ~= nil
        or hasSoilWorkArea
        or capabilities.tillageProfile ~= M.TILLAGE_PROFILES.NONE
    capabilities.isStonePicker = vehicle.spec_stonePicker ~= nil or hasStonePickerWorkArea

    local foldable = vehicle.spec_foldable
    capabilities.hasFoldable = foldable ~= nil
        and (foldable.hasFoldingParts == true or (foldable.foldingParts ~= nil and #foldable.foldingParts > 0))

    local hasOwnWheels = false
    local wheels = vehicle.spec_wheels
    if wheels ~= nil and wheels.wheels ~= nil then
        for _, wheel in ipairs(wheels.wheels) do
            if (wheel.visualWheels ~= nil and #wheel.visualWheels > 0)
                or (wheel.visualWheels == nil and (
                    (wheel.physics ~= nil and (tonumber(wheel.physics.radius) or 0) >= 0.15)
                    or (tonumber(wheel.radius) or 0) >= 0.15
                )) then
                hasOwnWheels = true
                break
            end
        end
    end
    capabilities.hasOwnWheels = hasOwnWheels

    local powerTakeOffs = vehicle.spec_powerTakeOffs
    capabilities.hasPtoInput = powerTakeOffs ~= nil
        and powerTakeOffs.inputPowerTakeOffs ~= nil
        and #powerTakeOffs.inputPowerTakeOffs > 0

    local hasHydraulicLines = false
    local connectionHoses = vehicle.spec_connectionHoses
    if connectionHoses ~= nil and connectionHoses.hoseNodes ~= nil then
        for _, hose in ipairs(connectionHoses.hoseNodes) do
            if hose.type == "hydraulicIn" or hose.type == "hydraulicOut" then
                hasHydraulicLines = true
                break
            end
        end
    end
    if seeding ~= nil and (seeding.fanDrive == "hydraulic" or seeding.meterDrive == "hydraulic") then
        hasHydraulicLines = true
    end
    if header ~= nil then
        hasHydraulicLines = hasHydraulicLines or header.hasHydraulicDrive or header.hasOwnHydraulicDrive
    end
    capabilities.hasHydraulicLines = supported
        and resolveImplementFeature("hydraulics.hasHydraulicLines", hasHydraulicLines, "construction")
        or hasHydraulicLines

    if seeding ~= nil and seeding.isFrontHopper then
        -- The lid linkage is not a working cylinder. Steering pivots only
        -- exist on the packer variants with a declared lubrication node.
        local packer = capabilities.tillageProfile == M.TILLAGE_PROFILES.ROLLER
        capabilities.hasHydraulicCylinders = false
        capabilities.isTrailed = false
        capabilities.hasRotatingSoilBearings = packer
        capabilities.hasTransportChassis = false
        capabilities.hasJointLubrication = packer
            and ADS_VehicleProfile.getCatalogValue(vehicle, "servicePoints.implementJointLubricationNode") ~= nil
        return
    end

    local plow = vehicle.spec_plow
    local trailer = vehicle.spec_trailer
    local hasTurnAnimation = plow ~= nil and plow.rotationPart ~= nil and plow.rotationPart.turnAnimation ~= nil
    local hasHydraulicActuator = capabilities.hasFoldable
        or hasTurnAnimation
        or (trailer ~= nil and trailer.tipSides ~= nil and #trailer.tipSides > 0)

    local hasCylinderTranslatingPart = false
    local hasHydraulicSoundActuator = false
    local cylindered = vehicle.spec_cylindered
    if cylindered ~= nil then
        if cylindered.movingParts ~= nil then
            for _, part in ipairs(cylindered.movingParts) do
                if part.translatingParts ~= nil and #part.translatingParts > 0 then
                    hasCylinderTranslatingPart = true
                end
                if part.playSound == true then
                    hasHydraulicSoundActuator = true
                end
            end
        end
        if not hasHydraulicSoundActuator and cylindered.movingTools ~= nil then
            for _, tool in ipairs(cylindered.movingTools) do
                if tool.playSound == true then
                    hasHydraulicSoundActuator = true
                    break
                end
            end
        end
    end

    local detectedHydraulicCylinders = hasHydraulicActuator
        or hasHydraulicSoundActuator
        or (capabilities.hasHydraulicLines and hasCylinderTranslatingPart)
    capabilities.hasHydraulicCylinders = supported
        and resolveImplementFeature("hydraulics.hasHydraulicCylinders", detectedHydraulicCylinders, "construction")
        or detectedHydraulicCylinders

    if mower ~= nil then
        capabilities.hasHydraulicLines = resolveImplementFeature("hydraulics.hasHydraulicLines",
            hasHydraulicLines or capabilities.hasHydraulicCylinders)
        capabilities.hasHydraulicCylinders = resolveImplementFeature("hydraulics.hasHydraulicCylinders",
            detectedHydraulicCylinders)
        capabilities.hasJointLubrication = mower.hasJoints
        capabilities.hasRotatingSoilBearings = false
        capabilities.isTrailed = hasTrailedJoint(vehicle.spec_attachable, hasOwnWheels)
        capabilities.hasTransportChassis = resolveImplementFeature("tillage.hasTransportChassis",
            hasOwnWheels and capabilities.isTrailed)
        return
    end

    if header ~= nil then
        -- A catalog or Setup exclusion takes precedence over broad native
        -- hints (e.g. folding support wheels, adjustment links, multi-couplers).
        capabilities.hasHydraulicLines = resolveImplementFeature("hydraulics.hasHydraulicLines",
            hasHydraulicLines or capabilities.hasHydraulicCylinders, "construction")
        capabilities.hasHydraulicCylinders = resolveImplementFeature("hydraulics.hasHydraulicCylinders",
            detectedHydraulicCylinders, "construction")
        header.hasJoints = resolveImplementFeature("header.hasJoints",
            capabilities.hasFoldable or capabilities.hasHydraulicCylinders or header.flex, "construction")
        capabilities.hasJointLubrication = header.hasJoints
        capabilities.hasRotatingSoilBearings = false
        capabilities.hasTransportChassis = false
        capabilities.isTrailed = false
        return
    end

    capabilities.isTrailed = hasTrailedJoint(vehicle.spec_attachable, capabilities.hasOwnWheels)
    local detectedRotatingBearings = (seeding ~= nil and (seeding.opener == "disc" or seeding.preparation == "powerHarrow"))
        or capabilities.tillageProfile == M.TILLAGE_PROFILES.DISC_HARROW
        or capabilities.tillageProfile == M.TILLAGE_PROFILES.ROLLER
        or vehicle.spec_powerHarrow ~= nil
        or (capabilities.tillageProfile ~= M.TILLAGE_PROFILES.NONE and M.findBearingGreaseNode(vehicle) ~= nil)
    local detectedTransportChassis = capabilities.hasOwnWheels == true and capabilities.isTrailed == true
    local hasAuthoredJointNode = vehicle.i3dMappings ~= nil
        and vehicle.i3dMappings.adsGreaseFrameJoints ~= nil
        and vehicle.i3dMappings.adsGreaseFrameJoints.nodeId ~= nil
        and vehicle.i3dMappings.adsGreaseFrameJoints.nodeId ~= 0
    local hasCatalogJointNode = ADS_VehicleProfile ~= nil
        and ADS_VehicleProfile.getObjectCatalogValue ~= nil
        and ADS_VehicleProfile.getObjectCatalogValue(vehicle, "servicePoints.implementJointLubricationNode") ~= nil
    local detectedJointLubrication = capabilities.hasFoldable == true
        or (seeding ~= nil and seeding.method == "precision")
        or hasTurnAnimation
        or hasAuthoredJointNode
        or hasCatalogJointNode

    if supported then
        capabilities.hasRotatingSoilBearings = resolveImplementFeature(
            "tillage.hasRotatingSoilBearings",
            detectedRotatingBearings,
            "construction"
        )
        capabilities.hasTransportChassis = (seeding == nil or seeding.isCombined == true) and resolveImplementFeature(
            "tillage.hasTransportChassis",
            detectedTransportChassis,
            "construction"
        )
        capabilities.hasJointLubrication = resolveImplementFeature(
            "tillage.hasJointLubrication",
            detectedJointLubrication,
            "construction"
        )
    else
        capabilities.hasRotatingSoilBearings = detectedRotatingBearings
        capabilities.hasTransportChassis = detectedTransportChassis
        capabilities.hasJointLubrication = false
    end
end

function M.onPostLoad(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystemImplement or nil
    if spec == nil then
        return
    end

    M.detectCapabilities(vehicle)
    if vehicle.spec_foldable ~= nil and type(vehicle.spec_foldable.foldAnimTime) == "number" then
        spec.lastFoldAnimTime = vehicle.spec_foldable.foldAnimTime
    end
end

-- ==========================================================
--                 HITCH CONTEXT AND EVENTS
-- ==========================================================

function M.onMovingToolChanged(vehicle, tool, speed, dt)
    if vehicle == nil or vehicle.isServer ~= true then
        return
    end
    local spec = vehicle.spec_AdvancedDamageSystemImplement
    if spec == nil or spec.isExcludedByPlayer then
        return
    end
    local loaderTools = spec.frontLoaderTools
    if loaderTools == nil and (spec.implementCapabilities == nil or spec.implementCapabilities.hasHydraulicCylinders ~= true) then
        return
    end
    if tool == nil or tool.isEasyControlTarget == true then
        return
    end
    local cyl = vehicle.spec_cylindered
    if cyl ~= nil and cyl.adsPassiveToolMotion == true then
        return
    end
    if speed == 0 or (dt == 0 and speed ~= nil) then
        return
    end
    if loaderTools ~= nil then
        if loaderTools[tool] then spec.lastFrontLoaderMotionTime = M.getSimulationTime() end
        return
    end
    local isConfirmedActuator = (tool.rotSpeed ~= nil and tool.rotationAxis ~= nil)
        or (tool.transSpeed ~= nil and tool.translationAxis ~= nil)
        or tool.animName ~= nil
    if not isConfirmedActuator then
        return
    end

    spec.lastHydraulicMotionTime = M.getSimulationTime()
    spec.lastHydraulicMotionSource = "movingTool"
end

function M.onFoldTimeChanged(vehicle, foldAnimTime)
    if vehicle == nil or vehicle.isServer ~= true then
        return
    end
    local spec = vehicle.spec_AdvancedDamageSystemImplement
    if spec == nil or spec.isExcludedByPlayer then
        return
    end
    if spec.implementCapabilities == nil
        or spec.implementCapabilities.hasHydraulicCylinders ~= true
        or spec.implementCapabilities.hasFoldable ~= true then
        return
    end
    if type(foldAnimTime) ~= "number" then
        return
    end
    if spec.lastFoldAnimTime == nil then
        spec.lastFoldAnimTime = foldAnimTime
        return
    end
    if math.abs(foldAnimTime - spec.lastFoldAnimTime) > 0.0001 then
        spec.lastHydraulicMotionTime = M.getSimulationTime()
        spec.lastHydraulicMotionSource = "fold"
    end
    spec.lastFoldAnimTime = foldAnimTime
end

local function isMarkerArea(area)
    return area.functionName == "processRidgeMarkerArea"
        or (WorkAreaType ~= nil and WorkAreaType.RIDGEMARKER ~= nil and area.type == WorkAreaType.RIDGEMARKER)
end

function M.updateHitchContext(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystemImplement or nil
    if spec == nil or spec.hitchContext == nil then
        return
    end

    local context = spec.hitchContext
    local attacher = vehicle.getAttacherVehicle ~= nil and vehicle:getAttacherVehicle() or nil
    local root = vehicle.getRootVehicle ~= nil and vehicle:getRootVehicle() or nil
    local isAttached = attacher ~= nil or (root ~= nil and root ~= vehicle)

    context.isAttached = isAttached
    context.rootVehicle = (isAttached and root ~= nil and root ~= vehicle and root.spec_motorized ~= nil) and root or nil

    if not isAttached then
        context.isLowered = false
    elseif vehicle.getIsImplementChainLowered ~= nil then
        context.isLowered = vehicle:getIsImplementChainLowered(false) == true
    elseif vehicle.getIsLowered ~= nil then
        context.isLowered = vehicle:getIsLowered(false) == true
    else
        context.isLowered = false
    end

    context.workAreaActive = false
    local workArea = vehicle.spec_workArea
    if workArea == nil or workArea.workAreas == nil then
        return
    end

    local seeding = spec.implementCapabilities and spec.implementCapabilities.seeding
    for _, area in ipairs(workArea.workAreas) do
        if (WorkAreaType == nil or area.type ~= WorkAreaType.AUXILIARY)
            and not (seeding and isMarkerArea(area)) then
            -- An active/eligible work area does not prove ground contact.
            local isAreaActive = vehicle.getIsWorkAreaActive ~= nil and vehicle:getIsWorkAreaActive(area) == true
            local isAreaProcessing = vehicle.getIsWorkAreaProcessing ~= nil
                and area.lastProcessingTime ~= nil and area.lastProcessingTime > 0
                and vehicle:getIsWorkAreaProcessing(area) == true
            if isAreaActive or isAreaProcessing then
                context.workAreaActive = true
                break
            end
        end
    end
end

-- ==========================================================
--                       OPERATING STATE
-- ==========================================================

local function getImplementSpeedKmh(vehicle, isAttached)
    if not isAttached and vehicle.rootNode ~= nil and getIsSleeping ~= nil and getIsSleeping(vehicle.rootNode) == true then
        return 0
    end
    if vehicle.getLastSpeed ~= nil then
        return math.abs(tonumber(vehicle:getLastSpeed(true)) or 0)
    end
    return 0
end

local function getAreaFieldSoilContact(vehicle, area)
    if FSDensityMapUtil ~= nil and FSDensityMapUtil.getFieldDataAtWorldPosition ~= nil
        and getWorldTranslation ~= nil and area ~= nil
        and area.groundReferenceNode ~= nil and area.groundReferenceNode.node ~= nil then
        local x, y, z = getWorldTranslation(area.groundReferenceNode.node)
        local isOnField, _, groundType = FSDensityMapUtil.getFieldDataAtWorldPosition(x, y, z)
        return isOnField == true or (tonumber(groundType) or 0) ~= 0
    end
    if vehicle.isOnField == true then
        return true
    end
    if vehicle.getIsOnField ~= nil then
        return vehicle:getIsOnField() == true
    end
    return false
end

local function classifyOffFieldSurface(vehicle, area)
    local wheels = vehicle ~= nil and vehicle.spec_wheels ~= nil and vehicle.spec_wheels.wheels or nil
    if wheels ~= nil and WheelContactType ~= nil and WheelContactType.OBJECT ~= nil then
        for _, wheel in ipairs(wheels) do
            local physics = wheel ~= nil and wheel.physics or nil
            if physics ~= nil and physics.contact == WheelContactType.OBJECT then
                return "paved"
            end
        end
    end

    local x, y, z = nil, nil, nil
    if getWorldTranslation ~= nil then
        local targetNode = (area ~= nil and area.groundReferenceNode ~= nil and isValidNode(area.groundReferenceNode.node)
            and area.groundReferenceNode.node)
            or (isValidNode(vehicle ~= nil and vehicle.rootNode or nil) and vehicle.rootNode or nil)
        if targetNode ~= nil then
            x, y, z = getWorldTranslation(targetNode)
        end
    end
    if x == nil or g_terrainNode == nil or getTerrainAttributesAtWorldPos == nil then
        return "none"
    end

    local _, _, _, depth = getTerrainAttributesAtWorldPos(g_terrainNode, x, y, z, true, true, true, true, false)
    local resolvedDepth = tonumber(depth)
    if resolvedDepth == nil or resolvedDepth ~= resolvedDepth or resolvedDepth == math.huge or resolvedDepth == -math.huge then
        return "none"
    end

    local cloggingConfig = ADS_Config ~= nil and ADS_Config.VEHICLE_STATE ~= nil
        and ADS_Config.VEHICLE_STATE.CLOGGING_SOURCES or nil
    local pavedMaxDepth = sanitizeFiniteNumber(cloggingConfig ~= nil and cloggingConfig.TERRAIN_PAVED_MAX_DEPTH or nil, 0.1)
    local softMinDepth = sanitizeFiniteNumber(cloggingConfig ~= nil and cloggingConfig.TERRAIN_SOFT_MIN_DEPTH or nil, 0.8)
    if resolvedDepth < pavedMaxDepth then
        return "paved"
    elseif resolvedDepth > softMinDepth then
        return "softTerrain"
    end
    return "hardTerrain"
end

local function detectWorkContact(vehicle, spec, isAttached, isMoving, now)
    local caps = spec.implementCapabilities
    if caps == nil or not isAttached or not isMoving then
        return false, nil, false, nil, false, "none"
    end
    if caps.seeding and caps.seeding.isFrontHopper then
        if caps.tillageProfile ~= M.TILLAGE_PROFILES.ROLLER or not spec.hitchContext.isLowered then
            return false, nil, false, nil, false, "none"
        end
        -- FS25 implements these packers as physical wheels, without a
        -- roller work area. Never synthesize field processing for them.
        local wheels = vehicle.spec_wheels and vehicle.spec_wheels.wheels
        for i = 1, wheels and #wheels or 0 do
            local physics = wheels[i].physics
            if physics and physics.hasGroundContact and physics.wheelShapeCreated ~= false then
                local field = getAreaFieldSoilContact(vehicle, nil)
                local surface = field and "field" or classifyOffFieldSurface(vehicle, nil)
                if surface == "paved" then return false, nil, false, nil, true, surface end
                return true, "packer", field, nil, false, surface
            end
        end
        return false, nil, false, nil, false, "none"
    end
    if caps.hasWorkAreas ~= true then
        return false, nil, false, nil, false, "none"
    end

    local workArea = vehicle.spec_workArea
    if workArea == nil or workArea.workAreas == nil then
        return false, nil, false, nil, false, "none"
    end

    local seeding = caps.seeding
    local processingWindowMs = getWorkProcessingWindowMs()
    local fieldArea, fieldSource
    local fallbackProcessing = nil
    local hasPavedContact = false
    local fallbackSurfaceType = nil
    for _, area in ipairs(workArea.workAreas) do
        local sowingArea = seeding ~= nil and M.isSowingWorkArea(area)
        if (WorkAreaType == nil or area.type ~= WorkAreaType.AUXILIARY)
            and area.requiresGroundContact ~= false
            and (not seeding or sowingArea or (seeding.isCombined and not isMarkerArea(area))) then
            local isAreaActive = vehicle.getIsWorkAreaActive ~= nil and vehicle:getIsWorkAreaActive(area) == true
            local hasProcessingStamp = area.lastProcessingTime ~= nil and area.lastProcessingTime > 0
            local isRecentlyProcessed = hasProcessingStamp and (
                (now >= area.lastProcessingTime and (now - area.lastProcessingTime) <= processingWindowMs)
                or (vehicle.getIsWorkAreaProcessing ~= nil and vehicle:getIsWorkAreaProcessing(area) == true)
            )
            -- A recent processing stamp survives lifting and reversing. Only
            -- use it for an active seed area. Switched-off openers can still
            -- contact soil when TurnOnVehicle has disabled their work area.
            local physicalContact = isAreaActive or isRecentlyProcessed
            if sowingArea then
                physicalContact = isAreaActive or (not seeding.isCombined
                    and area.needsSetIsTurnedOn and area.groundReferenceNode ~= nil
                    and area.groundReferenceNode.isActive == true
                    and (not area.onlyActiveWhenLowered or vehicle.getIsLowered == nil or vehicle:getIsLowered(false))
                    and (not area.disableBackwards or (vehicle.movingDirection or 1) > 0)
                    and vehicle.getIsTurnedOn ~= nil and not vehicle:getIsTurnedOn())
            end
            if physicalContact then
                local onField = getAreaFieldSoilContact(vehicle, area)
                if onField == true then
                    if fieldArea == nil then
                        fieldArea = area
                        fieldSource = isRecentlyProcessed and "processing" or "fieldSoil"
                    end
                    -- A cultivator can precede the seed area. Keep the primary
                    -- soil sample while checking every section until one sows.
                    if sowingArea and isAreaActive then spec.operatingState.sowingAreaActive = true end
                    if not seeding or spec.operatingState.sowingAreaActive then break end
                else
                    local surfaceType = classifyOffFieldSurface(vehicle, area)
                    if surfaceType == "paved" then
                        hasPavedContact = true
                    elseif isRecentlyProcessed then
                        if sowingArea and isAreaActive then spec.operatingState.sowingAreaActive = true end
                        if fallbackProcessing == nil then
                            fallbackProcessing = { area = area, surfaceType = surfaceType }
                        end
                    elseif fallbackSurfaceType == nil then
                        fallbackSurfaceType = surfaceType
                    end
                end
            end
        end
    end

    if fieldArea ~= nil then
        return true, fieldSource, true, fieldArea, false, "field"
    end
    if fallbackProcessing ~= nil then
        return true, "processing", false, fallbackProcessing.area, false, fallbackProcessing.surfaceType
    end
    if hasPavedContact then
        return false, nil, false, nil, true, "paved"
    end
    return false, nil, false, nil, false, fallbackSurfaceType or "none"
end

local function detectHydraulicMotion(vehicle, spec, now)
    if spec.implementCapabilities == nil or spec.implementCapabilities.hasHydraulicCylinders ~= true then
        return false, nil
    end

    if spec.implementCapabilities.hasFoldable == true and vehicle.spec_foldable ~= nil then
        local foldable = vehicle.spec_foldable
        for _, part in ipairs(foldable.foldingParts or {}) do
            if part.animationName ~= nil and vehicle.getIsAnimationPlaying ~= nil
                and vehicle:getIsAnimationPlaying(part.animationName) == true then
                return true, "fold"
            end
            if part.animCharSet ~= nil and part.animCharSet ~= 0
                and math.abs(tonumber(foldable.foldMoveDirection) or 0) > 0.1 then
                return true, "fold"
            end
        end
    end

    local plow = vehicle.spec_plow
    if plow ~= nil and plow.rotationPart ~= nil and plow.rotationPart.turnAnimation ~= nil
        and vehicle.getIsAnimationPlaying ~= nil
        and vehicle:getIsAnimationPlaying(plow.rotationPart.turnAnimation) == true then
        return true, "plow"
    end

    if vehicle.spec_trailer ~= nil and Trailer ~= nil then
        local tipState = vehicle.getTipState ~= nil and vehicle:getTipState() or vehicle.spec_trailer.tipState
        if (Trailer.TIPSTATE_OPENING ~= nil and tipState == Trailer.TIPSTATE_OPENING)
            or (Trailer.TIPSTATE_CLOSING ~= nil and tipState == Trailer.TIPSTATE_CLOSING) then
            return true, "trailer"
        end
    end

    if spec.implementCapabilities.header == nil and vehicle.spec_attachable ~= nil
        and vehicle.spec_attachable.lowerAnimation ~= nil and vehicle.getIsAnimationPlaying ~= nil
        and vehicle:getIsAnimationPlaying(vehicle.spec_attachable.lowerAnimation) == true then
        return true, "lowerAnim"
    end

    if ADS_Hydraulic ~= nil and ADS_Hydraulic.getHydraulicAnimations ~= nil
        and vehicle.getIsAnimationPlaying ~= nil then
        for animName in pairs(ADS_Hydraulic.getHydraulicAnimations(vehicle) or {}) do
            if vehicle:getIsAnimationPlaying(animName) == true then
                return true, "hydraulicAnim"
            end
        end
    end

    if spec.lastHydraulicMotionTime ~= nil and now >= spec.lastHydraulicMotionTime
        and (now - spec.lastHydraulicMotionTime) <= getHydraulicEventWindowMs() then
        return true, spec.lastHydraulicMotionSource or "movingTool"
    end

    return false, nil
end

-- FS25 leaves a dynamically carried header as its own root vehicle. Confirm
-- both sides of the mount, excluding objects merely inside the trigger.
local function getHeaderTransportTrailer(vehicle)
    if vehicle.getDynamicMountObject == nil then return nil end
    local trailer = vehicle:getDynamicMountObject()
    if trailer == nil or trailer == vehicle or trailer.isDeleted or trailer.isDeleting then return nil end
    local mount = trailer.spec_dynamicMountAttacher
    if mount and mount.dynamicMountedObjects and mount.dynamicMountedObjects[vehicle] then
        return trailer
    end
    return nil
end

local function isHeaderDriveActive(vehicle, combine)
    return combine ~= nil and vehicle.getIsTurnedOn ~= nil and vehicle:getIsTurnedOn() == true
        and (combine.getIsMotorStarted == nil or combine:getIsMotorStarted() == true)
end

function M.isChainDriveActive(vehicle)
    if ADS_Mowers ~= nil and ADS_Mowers.getProfile(vehicle) ~= nil then return (ADS_Mowers.getActivity(vehicle)) end
    local spec = vehicle.spec_AdvancedDamageSystemImplement
    if spec == nil or spec.implementCapabilities == nil then return false end
    if spec.implementCapabilities.header ~= nil then
        -- The cutter can start between samples, even at rest without crop flow.
        return isHeaderDriveActive(vehicle, ADS_Headers ~= nil and ADS_Headers.getCombine(vehicle) or nil)
    end
    return M.isMechanicalSeedMeterDriveActive(vehicle, spec.operatingState)
end

local function getHeaderActivity(vehicle, spec, now)
    local combine = ADS_Headers ~= nil and ADS_Headers.getCombine(vehicle) or nil
    local drive = isHeaderDriveActive(vehicle, combine)
    local lastHarvestTime = spec.headerLastHarvestTime
    local harvested = drive and lastHarvestTime ~= nil and now >= lastHarvestTime
        and (now - lastHarvestTime) <= getWorkProcessingWindowMs()
    -- A successful native work area can arrive before the cutter's load
    -- statistic for that frame. Keep that first sample active even at zero.
    local load = harvested and math.clamp(sanitizeFiniteNumber(spec.headerLastHarvestLoad, 0), 0.001, 1) or 0
    local hydraulic = (combine ~= nil or spec.implementCapabilities.header.hydraulicCylindersUseOwnCircuit)
        and detectHydraulicMotion(vehicle, spec, now)
    return drive, load, hydraulic and 1 or 0
end

function M.getHeaderActivity(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystemImplement or nil
    if spec == nil or spec.implementCapabilities == nil or spec.implementCapabilities.header == nil then
        return false, 0, 0
    end
    if (vehicle.getAttacherVehicle == nil or vehicle:getAttacherVehicle() == nil)
        and getHeaderTransportTrailer(vehicle) ~= nil then return false, 0, 0 end
    return getHeaderActivity(vehicle, spec, M.getSimulationTime())
end

local function updateCuttingOperatingState(vehicle, spec, now, isAttached)
    local state = spec.operatingState
    local mower = spec.implementCapabilities.mower
    local trailer = not mower and not isAttached and getHeaderTransportTrailer(vehicle) or nil
    local speedKmh = getImplementSpeedKmh(trailer or vehicle, isAttached or trailer ~= nil)
    local moving = speedKmh > getMovingSpeedThreshold()
    local drive, load, hydraulicMotion = false, 0, 0
    spec.headerTransportRoot = nil
    if mower then
        if isAttached then
            drive, load = ADS_Mowers.getActivity(vehicle)
            hydraulicMotion = detectHydraulicMotion(vehicle, spec, now) and 1 or 0
        end
        state.mowerDriveActive, state.mowerLoad = drive, load
    elseif trailer == nil then
        drive, load, hydraulicMotion = getHeaderActivity(vehicle, spec, now)
    elseif moving and trailer.getRootVehicle ~= nil then
        local root = trailer:getRootVehicle()
        if root and root ~= vehicle and root.spec_motorized and not root.isDeleted and not root.isDeleting then
            spec.headerTransportRoot = root
        end
    end
    local transporting = (isAttached or trailer ~= nil) and moving and load == 0
    local active = transporting or drive or hydraulicMotion > 0
    local rawLimit = vehicle.getRawSpeedLimit ~= nil and vehicle:getRawSpeedLimit() or vehicle.speedLimit
    rawLimit = math.max(sanitizeFiniteNumber(rawLimit, 0), 0)

    if not mower then
        state.headerDriveActive, state.headerHarvestLoad = drive, load
        state.headerHydraulicMotion, state.headerTransportActive = hydraulicMotion, transporting
    end
    state.speedKmh, state.isMoving = speedKmh, moving
    state.rawSpeedLimitKmh = rawLimit
    state.speedRatio = rawLimit > 0.1 and speedKmh / rawLimit or 0
    state.hasHydraulicMotion = hydraulicMotion > 0
    state.hasWorkContact = load > 0
    state.workContactSource = load > 0 and (mower and "mowing" or "harvest") or nil
    state.hasHardSurfaceContact = false
    state.isPtoActive = drive
    if drive then
        state.operatingMode = M.OPERATING_MODES.WORK_CONTACT
    elseif hydraulicMotion > 0 then
        state.operatingMode = M.OPERATING_MODES.HYDRAULIC_MOTION
    elseif transporting then
        state.operatingMode = M.OPERATING_MODES.TRANSPORT
    else
        state.operatingMode = M.OPERATING_MODES.STATIC
    end
    state.componentWearMode = active and M.WEAR_MODES.ACTIVE or M.WEAR_MODES.PASSIVE
end

local function getTillageDepthMode(vehicle)
    -- Check plow before cultivator so PlowPacker classifies as plow.
    if vehicle.spec_plow ~= nil then
        return M.TILLAGE_DEPTH_MODES.PLOW
    end
    local cultivator = vehicle.spec_cultivator
    if cultivator ~= nil then
        if cultivator.isSubsoiler == true then
            return M.TILLAGE_DEPTH_MODES.SUBSOILER
        end
        if cultivator.useDeepMode ~= false then
            return M.TILLAGE_DEPTH_MODES.DEEP
        end
        return M.TILLAGE_DEPTH_MODES.SHALLOW
    end
    return M.TILLAGE_DEPTH_MODES.NONE
end

local function sampleStoneAtPos(stoneMapId, firstCh, numCh, minVal, maxVal, maskVal, x, y, z)
    if x == nil or y == nil or z == nil then
        return 0, false
    end

    local bits = sanitizeFiniteNumber(getDensityAtWorldPos(stoneMapId, x, y, z), 0)
    local raw = math.floor(bits / (2 ^ firstCh)) % (2 ^ numCh)

    if raw >= minVal and raw <= maxVal then
        return raw - minVal + 1, true
    elseif raw == maskVal then
        return 0, true
    end

    return 0, false
end

local function sampleLeadingEdgeStones(activeWorkArea, dirNode, wx, wy, wz, stoneSystem, spec, distanceM)
    if stoneSystem == nil or stoneSystem.getDensityMapData == nil or getDensityAtWorldPos == nil then
        return 0, false
    end

    local stoneMapId, firstCh, numCh = stoneSystem:getDensityMapData()
    if stoneMapId == nil or stoneMapId == 0 then
        return 0, false
    end

    firstCh = sanitizeFiniteNumber(firstCh, 0)
    numCh = math.max(math.floor(sanitizeFiniteNumber(numCh, 3)), 1)

    local minVal, maxVal = 2, 4
    if stoneSystem.getMinMaxValues ~= nil then
        local sMin, sMax = stoneSystem:getMinMaxValues()
        minVal = sanitizeFiniteNumber(sMin, minVal)
        maxVal = sanitizeFiniteNumber(sMax, maxVal)
    end

    local maskVal = 1
    if stoneSystem.getMaskValue ~= nil then
        maskVal = sanitizeFiniteNumber(stoneSystem:getMaskValue(), maskVal)
    end

    local fx, fz = 0, 0
    if isValidNode(dirNode) and localDirectionToWorld ~= nil then
        local dx, _, dz = localDirectionToWorld(dirNode, 0, 0, 1)
        if dx ~= nil and dz ~= nil then
            local len = math.sqrt(dx * dx + dz * dz)
            if len > 0.0001 then
                fx = dx / len
                fz = dz / len
            end
        end
    end

    local stoneLevel = 0
    local stoneMask = false

    if activeWorkArea ~= nil
        and isValidNode(activeWorkArea.start)
        and isValidNode(activeWorkArea.width)
        and isValidNode(activeWorkArea.height)
        and getWorldTranslation ~= nil then
        local sx, sy, sz = getWorldTranslation(activeWorkArea.start)
        local wx2, wy2, wz2 = getWorldTranslation(activeWorkArea.width)
        local hx, hy, hz = getWorldTranslation(activeWorkArea.height)

        local ax, ay, az, bx, by, bz
        if (hx - sx) * fx + (hz - sz) * fz > 0 then
            ax, ay, az = hx, hy, hz
            bx, by, bz = hx + (wx2 - sx), hy + (wy2 - sy), hz + (wz2 - sz)
        else
            ax, ay, az = sx, sy, sz
            bx, by, bz = wx2, wy2, wz2
        end

        -- Treat the leading edge as the midpoint of the sampled stretch. Split
        -- it on a distance grid to capture narrow strips even at slow updates.
        -- Keep the strongest of the three lateral probes, then weight each
        -- slice by its length. Clean slices count towards the denominator.
        local span, phase, stride = 1, 0, 1
        if distanceM > 0 and (fx ~= 0 or fz ~= 0) then
            local config = ADS_Config.FACTORS.IMPLEMENT_STONE_IMPACT
            span = distanceM
            stride = math.max(config.SEEDER_SAMPLE_STEP_M, 0.1)
            phase = (spec.stoneSamplePhaseM or 0) % stride
            local limit = math.max(math.floor(config.SEEDER_MAX_SAMPLES), 1)
            if phase + span > stride * limit then
                stride, phase = span / limit, 0
            end
            local remainder = (phase + span) % stride
            -- Do not probe a round-off sliver on the wrong side of a boundary.
            spec.stoneSamplePhaseM = remainder < stride - 0.000001 and remainder or 0
        end
        -- Both halves of a cell split across two ticks use the same spatial
        -- midpoint. Only the length charged this tick is clipped to the interval.
        local from, weighted = 0, 0
        local cellStart = -phase
        repeat
            local to = math.min(cellStart + stride, span)
            local leadOffset = 0.5 + cellStart + (stride - span) * 0.5
            local strongest = 0
            for t = 0, 1, 0.5 do
                local px = ax + (bx - ax) * t + fx * leadOffset
                local py = ay + (by - ay) * t
                local pz = az + (bz - az) * t + fz * leadOffset
                local lvl, hasMask = sampleStoneAtPos(stoneMapId, firstCh, numCh, minVal, maxVal, maskVal, px, py, pz)
                strongest = math.max(strongest, lvl)
                stoneMask = stoneMask or hasMask
            end
            stoneLevel = math.max(stoneLevel, strongest)
            if distanceM > 0 and strongest > 0 then
                weighted = weighted + (to - from) * ADS_Factors.getStoneWeight(strongest)
            end
            from, cellStart = to, to
        until from >= span - 0.000001
        if distanceM > 0 then return stoneLevel, stoneMask, weighted / span end
    elseif isValidNode(dirNode) and localToWorld ~= nil then
        local lx, ly, lz = localToWorld(dirNode, 0, 0, 1.0)
        stoneLevel, stoneMask = sampleStoneAtPos(stoneMapId, firstCh, numCh, minVal, maxVal, maskVal, lx, ly, lz)
    elseif wx ~= nil then
        stoneLevel, stoneMask = sampleStoneAtPos(stoneMapId, firstCh, numCh, minVal, maxVal, maskVal, wx, wy, wz)
    end

    return stoneLevel, stoneMask
end

local function sampleWorkAreaLateralOffsetX(vehicle, activeWorkArea, dirNode)
    if not isValidNode(dirNode) or getWorldTranslation == nil or worldToLocal == nil then
        return 0
    end

    local nonPlowShareAreas = {}
    local allValidAreas = {}
    local workArea = vehicle ~= nil and vehicle.spec_workArea or nil
    if workArea ~= nil and workArea.workAreas ~= nil then
        for _, area in ipairs(workArea.workAreas) do
            if area ~= nil
                and (WorkAreaType == nil or area.type ~= WorkAreaType.AUXILIARY)
                and area.requiresGroundContact ~= false
                and isValidNode(area.start)
                and isValidNode(area.width)
                and isValidNode(area.height) then
                table.insert(allValidAreas, area)
                if WorkAreaType == nil or area.type ~= WorkAreaType.PLOW_SHARE then
                    table.insert(nonPlowShareAreas, area)
                end
            end
        end
    end

    local targetAreas = #nonPlowShareAreas > 0 and nonPlowShareAreas or allValidAreas
    if #targetAreas == 0
        and activeWorkArea ~= nil
        and isValidNode(activeWorkArea.start)
        and isValidNode(activeWorkArea.width)
        and isValidNode(activeWorkArea.height) then
        targetAreas = { activeWorkArea }
    end

    local sumX = 0
    local count = 0
    for _, area in ipairs(targetAreas) do
        local wx2, wy2, wz2 = getWorldTranslation(area.width)
        local hx, hy, hz = getWorldTranslation(area.height)
        if wx2 ~= nil and hx ~= nil then
            local midX = (wx2 + hx) * 0.5
            local midY = (wy2 + hy) * 0.5
            local midZ = (wz2 + hz) * 0.5
            local lx = worldToLocal(dirNode, midX, midY, midZ)
            if lx ~= nil then
                sumX = sumX + sanitizeFiniteNumber(lx, 0)
                count = count + 1
            end
        end
    end

    if count == 0 then
        return 0
    end
    return sumX / count
end

local function sampleWorkContactEnvironment(vehicle, spec, activeWorkArea, now, speedKmh, sampleDt)
    local wx, wy, wz = nil, nil, nil
    if getWorldTranslation ~= nil then
        local refNode = (activeWorkArea ~= nil
            and activeWorkArea.groundReferenceNode ~= nil
            and isValidNode(activeWorkArea.groundReferenceNode.node)
            and activeWorkArea.groundReferenceNode.node)
            or (isValidNode(vehicle.rootNode) and vehicle.rootNode or nil)
        if refNode ~= nil then
            wx, wy, wz = getWorldTranslation(refNode)
        end
    end

    local dirNode = resolveDirectionNode(vehicle)

    -- Sample slightly ahead of the implement when possible for pre-tillage ground type.
    local groundType = 0
    if dirNode ~= nil and localToWorld ~= nil then
        local lx, ly, lz = localToWorld(dirNode, 0, 0, 1.0)
        groundType = sampleGroundTypeAtPos(lx, ly, lz)
    end
    if groundType == 0 and wx ~= nil then
        groundType = sampleGroundTypeAtPos(wx, wy, wz)
    end
    local groundTypeName = getGroundTypeName(groundType)

    local groundWetness = 0
    local ambientTemperature = nil
    local weather = g_currentMission ~= nil
        and g_currentMission.environment ~= nil
        and g_currentMission.environment.weather
        or nil
    if weather ~= nil and weather.getGroundWetness ~= nil then
        groundWetness = math.clamp(sanitizeFiniteNumber(weather:getGroundWetness(), 0), 0, 1)
    end
    if weather ~= nil and weather.getCurrentTemperature ~= nil then
        local rawTemp = tonumber(weather:getCurrentTemperature())
        if rawTemp ~= nil and rawTemp == rawTemp and rawTemp ~= math.huge and rawTemp ~= -math.huge then
            ambientTemperature = rawTemp
        end
    end

    local stonesEnabled = g_currentMission ~= nil
        and g_currentMission.missionInfo ~= nil
        and g_currentMission.missionInfo.stonesEnabled == true
        and g_currentMission.stoneSystem ~= nil
        and (g_currentMission.stoneSystem.getMapHasStones == nil
            or g_currentMission.stoneSystem:getMapHasStones() == true)

    local stoneLevel = 0
    local stoneMask = false
    if stonesEnabled and getDensityAtWorldPos ~= nil
        and g_currentMission.stoneSystem.getDensityMapData ~= nil then
        local distanceM = 0
        if sampleDt ~= nil and sampleDt > 0 and M.hasSeedRowUnits(spec.implementCapabilities)
            and ADS_Config.FACTORS.IMPLEMENT_STONE_IMPACT.ENABLED ~= false then
            distanceM = sanitizeFiniteNumber(speedKmh * sampleDt / 3600, 0)
        end
        stoneLevel, stoneMask, spec.operatingState.stoneWeight = sampleLeadingEdgeStones(
            activeWorkArea,
            dirNode,
            wx,
            wy,
            wz,
            g_currentMission.stoneSystem,
            spec,
            distanceM
        )
    end

    local yawRateDegPerSec = 0
    local signedYawRateDegPerSec = 0
    if dirNode ~= nil and localDirectionToWorld ~= nil then
        local dx, _, dz = localDirectionToWorld(dirNode, 0, 0, 1)
        local yaw = math.atan2(dx, dz)
        if spec.lastHeadingYaw ~= nil and spec.lastHeadingSampleTime ~= nil and now > spec.lastHeadingSampleTime then
            local dtSec = (now - spec.lastHeadingSampleTime) / 1000
            if dtSec > 0 and dtSec <= 2.0 then
                local diff = (yaw - spec.lastHeadingYaw + math.pi) % (2 * math.pi) - math.pi
                signedYawRateDegPerSec = math.deg(diff) / dtSec
                yawRateDegPerSec = math.abs(signedYawRateDegPerSec)
            end
        end
        spec.lastHeadingYaw = yaw
        spec.lastHeadingSampleTime = now
    else
        spec.lastHeadingYaw = nil
        spec.lastHeadingSampleTime = nil
    end

    local turnCurvatureDegPerM = 0
    local turnRadiusM = 0
    local speedMps = sanitizeFiniteNumber(speedKmh, 0) / 3.6
    if speedMps > 0.1 then
        turnCurvatureDegPerM = yawRateDegPerSec / speedMps
        turnRadiusM = turnCurvatureDegPerM > 0.05 and (57.2957795 / turnCurvatureDegPerM) or 0
    end

    local workAreaOffsetX = sampleWorkAreaLateralOffsetX(vehicle, activeWorkArea, dirNode)
    local turnConfig = ADS_Config ~= nil and ADS_Config.FACTORS ~= nil and ADS_Config.FACTORS.IMPLEMENT_TURN_IN_SOIL or nil
    local offsetThreshold = sanitizeFiniteNumber(
        turnConfig ~= nil and turnConfig.OFFSET_ASYMMETRY_THRESHOLD_M or nil,
        0.35
    )
    local turnDirectionRelation = "sym"
    if math.abs(workAreaOffsetX) >= offsetThreshold and math.abs(signedYawRateDegPerSec) > 0.05 then
        turnDirectionRelation = (signedYawRateDegPerSec * workAreaOffsetX > 0) and "with" or "against"
    end

    return groundType, groundTypeName, groundWetness, ambientTemperature, stonesEnabled, stoneLevel, stoneMask,
        yawRateDegPerSec, signedYawRateDegPerSec, turnCurvatureDegPerM, turnRadiusM,
        workAreaOffsetX, turnDirectionRelation
end

local function getIsPtoActive(vehicle, spec, isAttached)
    if spec.implementCapabilities == nil or spec.implementCapabilities.hasPtoInput ~= true or not isAttached then
        return false
    end
    if vehicle.getDoConsumePtoPower ~= nil then
        return vehicle:getDoConsumePtoPower() == true
    end
    if vehicle.getIsTurnedOn ~= nil then
        return vehicle:getIsTurnedOn() == true
    end
    return false
end

function M.updateOperatingState(vehicle, now, sampleDt)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystemImplement or nil
    if vehicle == nil or spec == nil or spec.operatingState == nil then
        return
    end

    now = now or M.getSimulationTime()
    local isAttached = spec.hitchContext ~= nil and spec.hitchContext.isAttached == true
    if spec.implementCapabilities ~= nil and (spec.implementCapabilities.header or spec.implementCapabilities.mower) then
        updateCuttingOperatingState(vehicle, spec, now, isAttached)
        return
    end
    local speedKmh = getImplementSpeedKmh(vehicle, isAttached)
    local isMoving = speedKmh > getMovingSpeedThreshold()
    local state = spec.operatingState
    local seeding = spec.implementCapabilities and spec.implementCapabilities.seeding
    if seeding then
        state.sowingAreaActive = false
        state.stoneWeight = nil
    end
    local hasWorkContact, workContactSource, isOnFieldSoil, activeWorkArea, hasHardSurfaceContact, surfaceType =
        detectWorkContact(vehicle, spec, isAttached, isMoving, now)
    local hasHydraulicMotion, hydraulicMotionSource = detectHydraulicMotion(vehicle, spec, now)
    local rootVehicle = spec.hitchContext ~= nil and spec.hitchContext.rootVehicle or nil
    local isOnField = (hasWorkContact and isOnFieldSoil)
        or (isMoving and (
            (vehicle.getIsOnField ~= nil and vehicle:getIsOnField() == true)
            or (rootVehicle ~= nil and rootVehicle.getIsOnField ~= nil and rootVehicle:getIsOnField() == true)
            or surfaceType == "field"
        ))

    local operatingMode = M.OPERATING_MODES.STATIC
    local componentWearMode = M.WEAR_MODES.PASSIVE
    if hasWorkContact then
        operatingMode = M.OPERATING_MODES.WORK_CONTACT
        componentWearMode = M.WEAR_MODES.ACTIVE
    elseif hasHydraulicMotion then
        operatingMode = M.OPERATING_MODES.HYDRAULIC_MOTION
        componentWearMode = M.WEAR_MODES.ACTIVE
    elseif hasHardSurfaceContact then
        operatingMode = M.OPERATING_MODES.TRANSPORT
        componentWearMode = M.WEAR_MODES.ACTIVE
    elseif isMoving then
        operatingMode = M.OPERATING_MODES.TRANSPORT
        componentWearMode = M.WEAR_MODES.IDLE
    end

    local rawLimit
    if vehicle.getRawSpeedLimit ~= nil then
        rawLimit = tonumber(vehicle:getRawSpeedLimit())
    else
        rawLimit = tonumber(vehicle.speedLimit)
    end
    local rawSpeedLimitKmh = 0
    if rawLimit ~= nil and rawLimit == rawLimit and rawLimit ~= math.huge and rawLimit ~= -math.huge and rawLimit > 0 then
        rawSpeedLimitKmh = rawLimit
    end
    local speedRatio = rawSpeedLimitKmh > 0.1 and (speedKmh / rawSpeedLimitKmh) or 0

    local pc = vehicle.spec_powerConsumer
    local maxForce = pc ~= nil and math.max(sanitizeFiniteNumber(pc.maxForce, 0), 0) or 0
    local rawPowerMultiplier = (isAttached and vehicle.getPowerMultiplier ~= nil)
        and math.max(sanitizeFiniteNumber(vehicle:getPowerMultiplier(), 0), 0)
        or 0
    local powerMultiplier = math.clamp(rawPowerMultiplier, 0, 1)
    local effectiveDraftForce = maxForce * powerMultiplier
    local rawDraftForce = maxForce * rawPowerMultiplier

    local groundType = 0
    local groundTypeName = "NONE"
    local groundWetness = 0
    local ambientTemperature = nil
    local stonesEnabled = false
    local stoneLevel = 0
    local stoneMask = false
    local yawRateDegPerSec = 0
    local signedYawRateDegPerSec = 0
    local turnCurvatureDegPerM = 0
    local turnRadiusM = 0
    local workAreaOffsetX = 0
    local turnDirectionRelation = "sym"

    if hasWorkContact == true then
        groundType, groundTypeName, groundWetness, ambientTemperature, stonesEnabled, stoneLevel, stoneMask,
            yawRateDegPerSec, signedYawRateDegPerSec, turnCurvatureDegPerM, turnRadiusM,
            workAreaOffsetX, turnDirectionRelation =
            sampleWorkContactEnvironment(vehicle, spec, activeWorkArea, now, speedKmh, sampleDt)
    else
        spec.lastHeadingYaw = nil
        spec.lastHeadingSampleTime = nil
    end

    if seeding and seeding.isFrontHopper then
        -- GIANTS can turn on every compatible source. Only the single
        -- chamber actually losing material under power drives meter wear.
        local level = isAttached and vehicle.getFillUnitFillLevel ~= nil and vehicle:getFillUnitFillLevel(1) or nil
        state.hopperMeterActive = isMoving and level ~= nil and state.hopperFillLevel ~= nil
            and level < state.hopperFillLevel and vehicle.getIsTurnedOn ~= nil and vehicle:getIsTurnedOn() == true
            and (rootVehicle == nil or rootVehicle.getIsMotorStarted == nil or rootVehicle:getIsMotorStarted() == true)
        state.hopperFillLevel = level
    elseif seeding then
        state.seedSupplyActive = state.sowingAreaActive and hasSeedSupply(vehicle)
    end
    state.operatingMode = operatingMode
    state.componentWearMode = componentWearMode
    state.speedKmh = speedKmh
    state.isMoving = isMoving
    state.hasWorkContact = hasWorkContact
    state.workContactSource = workContactSource
    state.isOnField = isOnField == true
    state.isOnFieldSoil = isOnFieldSoil
    state.hasHardSurfaceContact = hasHardSurfaceContact == true
    state.surfaceType = surfaceType or "none"
    state.hasHydraulicMotion = hasHydraulicMotion
    state.hydraulicMotionSource = hydraulicMotionSource
    state.rawSpeedLimitKmh = rawSpeedLimitKmh
    state.speedRatio = speedRatio
    state.tillageDepthMode = getTillageDepthMode(vehicle)
    state.maxForce = maxForce
    state.powerMultiplier = powerMultiplier
    state.rawPowerMultiplier = rawPowerMultiplier
    state.effectiveDraftForce = effectiveDraftForce
    state.rawDraftForce = rawDraftForce
    state.groundType = groundType
    state.groundTypeName = groundTypeName
    state.groundWetness = groundWetness
    state.ambientTemperature = ambientTemperature
    state.stonesEnabled = stonesEnabled
    if spec.stoneSamplePhaseM ~= nil and state.stoneWeight == nil then spec.stoneSamplePhaseM = nil end
    state.stoneLevel = stoneLevel
    state.stoneMask = stoneMask
    state.yawRateDegPerSec = yawRateDegPerSec
    state.signedYawRateDegPerSec = signedYawRateDegPerSec
    state.turnCurvatureDegPerM = turnCurvatureDegPerM
    state.turnRadiusM = turnRadiusM
    state.workAreaOffsetX = workAreaOffsetX
    state.turnDirectionRelation = turnDirectionRelation
    state.isPtoActive = getIsPtoActive(vehicle, spec, isAttached)

    local hasSoilTools = spec.implementCapabilities ~= nil and spec.implementCapabilities.hasSoilTools == true
    local isStonePicker = spec.implementCapabilities ~= nil and spec.implementCapabilities.isStonePicker == true

    if hasWorkContact == true and hasSoilTools then
        if spec.wasInWorkContact ~= true then
            local entryConfig = ADS_Config ~= nil and ADS_Config.FACTORS ~= nil
                and ADS_Config.FACTORS.IMPLEMENT_ENTRY_SHOCK or nil
            local cooldownMs = math.max(sanitizeFiniteNumber(
                entryConfig ~= nil and entryConfig.REENTRY_COOLDOWN_MS or nil,
                1500
            ), 0)
            local wasOutLongEnough = spec.lastWorkContactTime == nil
                or (now - spec.lastWorkContactTime) >= cooldownMs
            if spec.sawLiftedSinceContact == true or wasOutLongEnough then
                state.lastEntrySpeedKmh = speedKmh
                if vehicle.isServer == true and ADS_Factors ~= nil and ADS_Factors.recordImplementEntryShock ~= nil then
                    ADS_Factors.recordImplementEntryShock(vehicle, speedKmh, rawSpeedLimitKmh, now)
                end
            end
            spec.sawLiftedSinceContact = false
        end
        spec.wasInWorkContact = true
        spec.lastWorkContactTime = now
    else
        spec.wasInWorkContact = false
        if spec.hitchContext == nil or spec.hitchContext.isAttached ~= true or spec.hitchContext.isLowered ~= true then
            spec.sawLiftedSinceContact = true
        end
    end

    state.lastEntrySpeedKmh = tonumber(state.lastEntrySpeedKmh) or 0

    if hasWorkContact == true and not isStonePicker and stonesEnabled == true and stoneLevel > 0 then
        if spec.wasOnStone == true and spec.lastStoneSampleTime ~= nil and now > spec.lastStoneSampleTime then
            local dtSec = math.min((now - spec.lastStoneSampleTime) / 1000, 2.0)
            spec.stoneContactDistanceM = (tonumber(spec.stoneContactDistanceM) or 0) + (speedKmh / 3.6) * dtSec
        end

        local stoneConfig = ADS_Config ~= nil and ADS_Config.FACTORS ~= nil
            and ADS_Config.FACTORS.IMPLEMENT_STONE_IMPACT or nil
        local cooldownMs = math.max(sanitizeFiniteNumber(
            stoneConfig ~= nil and stoneConfig.HIT_COOLDOWN_MS or nil,
            1000
        ), 0)
        local continuousDistanceM = math.max(sanitizeFiniteNumber(
            stoneConfig ~= nil and stoneConfig.CONTINUOUS_HIT_DISTANCE_M or nil,
            5.0
        ), 0)
        local cooldownElapsed = spec.lastStoneHitTime == nil or (now - spec.lastStoneHitTime) >= cooldownMs
        local isFreshStoneEntry = spec.wasOnStone ~= true
        if cooldownElapsed and (isFreshStoneEntry or (tonumber(spec.stoneContactDistanceM) or 0) >= continuousDistanceM) then
            if vehicle.isServer == true and ADS_Factors ~= nil and ADS_Factors.recordImplementStoneImpact ~= nil then
                if ADS_Factors.recordImplementStoneImpact(vehicle, stoneLevel, speedKmh, now) == true then
                    spec.lastStoneHitTime = now
                    spec.stoneContactDistanceM = 0
                end
            end
        end
        spec.wasOnStone = true
        spec.lastStoneSampleTime = now
    else
        spec.wasOnStone = false
        spec.stoneContactDistanceM = 0
        spec.lastStoneSampleTime = nil
    end
end

-- ==========================================================
--                   SIMULATION INACTIVITY
-- ==========================================================

-- FS counts time on an attached tool while its carrier is running. ADS
-- also detects work that can take place without a native hour meter.
function M.isOperatingForSetup(vehicle)
    if vehicle.getIsOperating ~= nil and vehicle:getIsOperating() then return true end
    local state = vehicle.spec_AdvancedDamageSystemImplement.operatingState
    return state ~= nil and (state.isMoving or state.hasWorkContact or state.hasHydraulicMotion
        or state.headerDriveActive or state.componentWearMode == M.WEAR_MODES.ACTIVE)
end

function M.isRootVehicleInactive(rootVehicle)
    if rootVehicle == nil then
        return true
    end
    if rootVehicle.spec_AdvancedDamageSystem ~= nil
        and ADS_VehicleState ~= nil
        and ADS_VehicleState.getIsSimulationInactive ~= nil then
        return ADS_VehicleState.getIsSimulationInactive(rootVehicle) == true
    end
    local motorOff = MotorState ~= nil and MotorState.OFF ~= nil
        and rootVehicle.getMotorState ~= nil and rootVehicle:getMotorState() == MotorState.OFF
    if not motorOff then
        return false
    end
    if rootVehicle.getIsMotorStarted ~= nil and rootVehicle:getIsMotorStarted() == true then
        return false
    end
    if rootVehicle.getIsAIActive ~= nil and rootVehicle:getIsAIActive() == true then
        return false
    end
    if rootVehicle.getIsTurnedOn ~= nil and rootVehicle:getIsTurnedOn() == true then
        return false
    end
    return true
end

function M.isSimulationInactive(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystemImplement or nil
    if spec == nil then
        return true
    end
    local operatingState = spec.operatingState
    if operatingState == nil or operatingState.operatingMode ~= M.OPERATING_MODES.STATIC then
        return false
    end
    local context = spec.hitchContext
    if context == nil or context.isAttached ~= true then
        return true
    end
    return M.isRootVehicleInactive(context.rootVehicle)
end

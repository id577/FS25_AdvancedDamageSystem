-- Field work must transfer one filter, and an empty slot must block the starter.
local function equal(actual, expected, label)
    assert(actual == expected, label .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end

g_currentModDirectory, g_currentModName = "", "ADS"
g_time, g_server, g_client = 0, {}, {}
MotorState = {OFF = 0, IGNITION = 1, STARTING = 2, ON = 3}
getWorldTranslation = function() return 0, 0, 0 end
localToWorld = function(_, x, y, z) return x, y, z end
math.clamp = function(value, minimum, maximum) return math.min(math.max(value, minimum), maximum) end
AdvancedDamageSystem = {
    sanitizeNumber = function(value, fallback, minimum, maximum)
        return math.clamp(tonumber(value) or fallback, minimum or -math.huge, maximum or math.huge)
    end,
    getVehicleCapabilities = function() end,
    hasStoreCategory = function() return false end,
    getVehicleCapability = function() return false end
}
ADS_Components = {hasComponentSystem = function() return true end}
ADS_Workshop = {canUseServiceTools = function() return true end, hasServicePartner = function() return false end}
ADS_PlayerWorkshop = {hasActiveWork = function() return false end}
ADS_VehicleProfile = {
    getCatalogValue = function() return {0, 0, 0} end,
    getFluidCapacityFamily = function() return "tractor" end,
    getFrontCoolingPosition = function() end,
    getConsumableGrade = function() return nil end
}
local removed, serviceRecords
ADS_ConsumableActionEvent = {
    broadcastRemoval = function(_, key) removed = key end,
    refreshDialogs = function() end
}
ADS_Maintenance = {
    PROCEDURE_TYPES = {REPLACE_CONSUMABLE = "replace"},
    recordManualService = function(_, _, key) serviceRecords = key end
}
ADS_ServiceMaterial = {consumeCost = function() return 0 end}

dofile("scripts/ADS_Config.lua")
dofile("scripts/core/ADS_Consumables.lua")
dofile("scripts/core/ADS_ServicePoints.lua")
dofile("scripts/items/ADS_Canisters.lua")
dofile("scripts/core/ADS_FieldFilters.lua")
local parts, field = ADS_Consumables, ADS_FieldFilters
local key = "oilFilter"
local vehicle = {
    rootNode = 1, isServer = true, spec_AdvancedDamageSystem = {}, model = "tractor.xml",
    getOwnerFarmId = function() return 1 end, getLastSpeed = function() return 0 end,
    getMotorState = function(self) return self.motorState end,
    getIsMotorStarted = function() return false end, motorState = MotorState.OFF
}
parts.initializeState(vehicle)
local installed = parts.getConsumableState(vehicle, key)
installed.clogging, installed.tier, installed.lastReplacementOperatingHours = 0.36, "PREMIUM", 120
local tool, player, loadFilter, dropped
player = {
    farmId = 1, rootNode = 2, getIsInVehicle = function() return false end,
    getHeldHandTool = function() return tool end
}
local pliers = {typeName = "ADS.adsFilterPliers", [ADS_Canisters.HAND_TOOL_SPEC_NAME] = {}}
ADS_Canisters.releaseServer = function(owner, held)
    equal(owner, player, "the player puts down the pliers")
    equal(held, pliers, "the pliers are the tool being put down")
    dropped, tool = held, nil
    return true
end
ADS_SparePartsBox = {
    isLooseFilter = function(item) return item ~= nil and not item.isDeleted end,
    isReserved = function() return false end,
    getState = function(item) return item.state end,
    getVehicleModelKey = function(target) return target.model end,
    spawnBox = function(target, targetKey, tier, options)
        assert(loadFilter == nil, "only one loose item can load per vehicle")
        local item = {state = {
            componentId = targetKey, vehicleModel = target.model, tier = tier,
            resource = options.partState.resource, isUsed = options.isUsed
        }, delete = function(self) self.isDeleted = true end}
        loadFilter = function(loaded)
            loadFilter = nil
            options.callback(loaded and item or nil)
            return item
        end
        return true
    end
}
ADS_Canisters.gripServer = function(_, item)
    equal(tool, nil, "pliers are on the ground before gripping")
    tool = {[ADS_Canisters.HAND_TOOL_SPEC_NAME] = {vehicle = item, filterGripNode = 3},
        getCarryingPlayer = function() return player end}
end
ADS_Canisters.deleteProxyDeferred = function() tool = nil end
local cfg = ADS_Config.SERVICE_POINTS.FIELD_FILTER

tool = pliers
equal(field.getPointOffset(vehicle, "hydraulicOilFilter", tool), nil, "no filter for a shared hydraulic circuit")
vehicle.motorState = MotorState.IGNITION
equal(field.requestServer(vehicle, key, player, true), false, "no work with ignition on")
vehicle.motorState = MotorState.OFF
equal(field.requestServer(vehicle, key, player, true), true, "begin removal")
equal(field.requestServer(vehicle, key, player, false), true, "early completion is held")
field.updateServer()
equal(loadFilter, nil, "duration is enforced on the server")
g_time = cfg.REMOVE_MS
field.updateServer()
equal(installed.installed, true, "asset load happens before removal")
loadFilter(false)
equal(installed.installed, true, "failed asset load keeps slot fitted")

equal(field.requestServer(vehicle, key, player, true), true, "retry removal")
g_time = g_time + cfg.REMOVE_MS
equal(field.requestServer(vehicle, key, player, false), true, "finish removal")
local filter = loadFilter(true)
equal(dropped, pliers, "pliers are put down")
equal(removed, key, "removal broadcast")
equal(parts.getMissingFieldFilter(vehicle), key, "engine sees missing filter")
equal(installed.installed, false, "slot is empty")
equal(parts.getVisualConditionKey(key, installed), "ads_inspection_status_dismantled",
    "inspection window shows the removed filter as dismantled")
equal(filter.state.tier, "PREMIUM", "removed filter retains quality")
equal(filter.state.resource, 0.64, "removed filter retains condition")
equal(#field.getPointKeys(tool), 1, "handheld filter has one point")
equal(field.getPointKeys(tool)[1], key, "handheld filter only matches its own slot")
installed.installed = true
assert(field.getPointOffset(vehicle, key, tool) ~= nil, "a fitted slot still shows the held filter's point")
equal(field.getPointBlockKey(vehicle, player, key, tool), "ads_field_filter_remove_first",
    "a fitted slot asks to remove the old filter with the pliers")
installed.installed = false
equal(field.getPointBlockKey(vehicle, player, key, tool), nil, "an empty slot takes the held filter")

local performanceFile = assert(io.open("scripts/core/ADS_VehiclePerformance.lua", "r"))
local source = performanceFile:read("*a")
performanceFile:close()
local start = assert(source:find("function ADS_VehiclePerformance.startMotor", 1, true))
local finish = assert(source:find("--               GEAR_SHIFT_FAILURE_CHANCE", start, true))
ADS_VehiclePerformance = {resolveEffect = function() return nil end}
assert(loadstring("local M = ADS_VehiclePerformance; local getEffectState = function() end\n"
    .. source:sub(start, finish - 1)))()
local warning, nativeCalls = nil, 0
g_i18n = {getText = function(_, name) return name == "ads_engine_start_missing_filter" and "Missing: %s" or name end}
g_currentMission = {controlledVehicle = vehicle, showBlinkingWarning = function(_, message) warning = message end}
local function nativeStart() nativeCalls = nativeCalls + 1 end
ADS_VehiclePerformance.startMotor(vehicle, nativeStart, false, true)
equal(nativeCalls, 0, "engine must not start with a missing filter")
equal(warning, "Missing: ads_ws_consumable_oil_filter", "warning identifies the missing filter")

vehicle.model = "other.xml"
assert(field.getPointOffset(vehicle, key, tool) ~= nil, "another model still shows the held filter's point")
equal(field.getPointBlockKey(vehicle, player, key, tool), "ads_field_filter_wrong_vehicle",
    "wrong model cannot use filter")
vehicle.model = "tractor.xml"
tool.firstPersonNode, tool.i3dMappings = 4, {filterGrip = 3}
I3DUtil = {indexToObject = function(_, name, mappings) return mappings[name] end}
getParent = function() return 5 end
local x, y, z, yaw = 0, 0.067, 0, 2.3
getRotation = function() return 0, yaw, 0 end
setRotation = function(_, _, value) yaw = value end
getTranslation = function() return x, y, z end
setTranslation = function(_, tx, ty, tz) x, y, z = tx, ty, tz end
localDirectionToLocal = function(view, parent, dx, dy, dz)
    assert(view == 4 and parent == 5 and dx == 0 and dy == 0 and dz == -1, "view axis in the grip's parent")
    return 0.6, 0, -0.8
end
g_gui = {getIsGuiVisible = function() return false end}
local played
ADS_Audio = {
    play2D = function(sound) played = sound; return true end,
    getPlaybackElapsed = function() end,
    stop = function(_, sound) equal(sound, played, "stop the installation sound") end
}
ADS_ConsumableActionRequestEvent = {
    BEGIN_FILTER = "begin",
    FINISH_FILTER = "finish",
    send = function(target, filterKey, operation)
        return field.requestServer(target, filterKey, player, operation == "begin")
    end
}
equal(field.startClient(vehicle, key, player, tool), true, "begin installation")
equal(played, "player.servicePoint.filterScrewIn", "installation requests the screw-in sample")
g_time = g_time + cfg.INSTALL_MS / 2
field.updateClient()
equal(x, cfg.INSTALL_REACH_METERS / 2 * 0.6, "filter moves along the view axis")
equal(y, 0.067, "filter stays at the same height")
equal(z, cfg.INSTALL_REACH_METERS / 2 * -0.8, "filter moves away from the player")
assert(yaw ~= 2.3, "filter also rotates")
field.stopClient()
equal(x, 0, "cancellation resets translation")
equal(z, 0, "cancellation resets depth")
equal(yaw, 2.3, "cancellation resets rotation")
equal(field.startClient(vehicle, key, player, tool), true, "restart installation")
g_time = g_time + cfg.INSTALL_MS
field.updateClient()
equal(parts.getMissingFieldFilter(vehicle), nil, "start interlock is released")
equal(filter.isDeleted, true, "physical filter is consumed")
equal(tool, nil, "hand proxy is released")
equal(serviceRecords, key, "installation is recorded")
equal(installed.clogging, 0.36, "reinstallation retains clogging")
equal(installed.lastReplacementOperatingHours, 120, "reinstallation does not reset the replacement interval")
ADS_VehiclePerformance.startMotor(vehicle, nativeStart, false, true)
equal(nativeCalls, 1, "normal starter resumes")
print("ADS_FieldFiltersTest: PASS")

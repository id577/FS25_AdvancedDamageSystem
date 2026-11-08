-- A network request from the wrench must pass the same checks as a local
-- confirmation before it can enter the existing drain and sync paths.
dofile("scripts/ADS_Config.lua")
Class = function(class) return {__index = class} end
Event = {new = function(mt) return setmetatable({}, mt) end}
InitEventClass = function() end
dofile("scripts/core/ADS_ServicePoints.lua")
dofile("scripts/events/ADS_ConsumableActionEvent.lua")

local key = ADS_ServicePoints.MOTOR_OIL
local operation = ADS_ConsumableActionRequestEvent.FIELD_DRAIN
local position = {[1] = {0, 0, 0}, [2] = {0, 0, 1}}
getWorldTranslation = function(node) return unpack(position[node]) end
localToWorld = function(node, x, y, z)
    local origin = position[node]
    return origin[1] + x, origin[2] + y, origin[3] + z
end

local level, applied, sync = 1, 0, nil
local coolantEnabled, separateHydraulics, lastFluid = false, false, nil
local vehicle = {
    rootNode = 1, spec_AdvancedDamageSystem = {}, owner = 1, speed = 0,
    getOwnerFarmId = function(self) return self.owner end,
    getIsSynchronized = function() return true end,
    getLastSpeed = function(self) return self.speed end,
    getIsMotorStarted = function(self) return self.running end
}
local wrench = {}
local player = {
    farmId = 1, rootNode = 2, held = wrench,
    getIsInVehicle = function(self) return self.inVehicle end,
    getHeldHandTool = function(self) return self.held end,
    getIsHoldingHandTool = function(self) return self.held ~= nil end
}
local connection = {getIsServer = function() return false end}
g_localPlayer = player
g_currentMission = {
    connectionsToPlayer = {[connection] = player},
    userManager = {getUserIdByConnection = function() return 12 end}
}
g_farmManager = {getFarmByUserId = function() return {farmId = player.farmId} end}
g_server = {broadcastEvent = function(_, event) sync = event end}
local motorMarker
ADS_VehicleProfile = {getCatalogValue = function(_, path)
    if path == "servicePoints.motorOilDrain" then return {0, 0.6, 1} end
    if path == "servicePoints.motorOilMarker" then return motorMarker end
end, getFluidCapacityFamily = function() return "tractor" end}
local function wheel(x, z)
    return {node = 1, physics = {positionX = x, positionY = 0.9, positionZ = z, radius = 0.7}}
end
vehicle.spec_wheels = {wheels = {wheel(-1, 1.4), wheel(1, 1.4), wheel(-1, -1.4), wheel(1, -1.4)}}
localToLocal = function(_, _, x, y, z) return x, y, z end
ADS_Workshop = {hasServicePartner = function(_, farmId) return farmId == 2 end}
ADS_PlayerWorkshop = {
    isImpactWrench = function(tool) return tool == wrench end,
    hasActiveWork = function(target) return target.busy end
}
ADS_Consumables = {
    isConsumableApplicable = function(_, consumableKey)
        return consumableKey == key or consumableKey == "transmissionHydraulicOil"
            or (consumableKey == "coolant" and coolantEnabled)
            or (consumableKey == "hydraulicOil" and separateHydraulics)
    end,
    getFluidRoomLiters = function() return 20 * (1 - level), 20, level end,
    drainFluid = function(target, consumableKey, liters)
        assert(target == vehicle)
        lastFluid = consumableKey
        applied = applied + 1
        level = liters == nil and 0 or math.max(level - liters / 20, 0)
        return true
    end,
    getConsumableState = function() return {level = level} end
}

local function request(amount, consumableKey, requestOperation)
    ADS_ConsumableActionRequestEvent.new(vehicle, consumableKey or key, requestOperation or operation, amount):run(connection)
end

request(5)
assert(applied == 1 and level == 0.75 and sync.operation == "drain" and sync.value == level)

vehicle.running = true
request(5)
assert(not ADS_ConsumableActionRequestEvent.send(vehicle, key, operation, 5))
vehicle.running = false
vehicle.speed = -2
request(5)
vehicle.speed = 0
vehicle.busy = true
request(5)
vehicle.busy = false
player.inVehicle = true
request(5)
player.inVehicle = false
player.held = {}
request(5)
player.held = wrench
position[2][3] = 6
request(5)
position[2][3] = 1
player.farmId = 3
request(5)
player.farmId = 2
request(5, "coolant")
request(math.huge)
request(-2)
assert(applied == 1, "rejected requests must leave the oil untouched")

request(-1)
assert(applied == 2 and level == 0, "service partner may drain all")
request(-1)
assert(applied == 2, "empty drain cannot run again")

level = 1
player.held = nil
request(5, key, "drain")
assert(applied == 3 and level == 0.75, "inspection drain preserves its original rules")

player.held, coolantEnabled = wrench, true
local _, _, coolantZ = ADS_ServicePoints.getDrainPosition(vehicle, "coolant")
local _, _, gearboxZ = ADS_ServicePoints.getDrainPosition(vehicle, "transmissionHydraulicOil")
assert(coolantZ > 1.4 and gearboxZ < 0, "coolant and gearbox points are at opposite ends")
assert(ADS_ServicePoints.getDrainPosition(vehicle, "hydraulicOil") == nil, "shared circuit has no separate point")
position[2][3] = gearboxZ
request(1, "hydraulicOil")
assert(applied == 3, "shared circuit refuses a separate hydraulic drain")
request(1, "transmissionHydraulicOil")
assert(applied == 4 and lastFluid == "transmissionHydraulicOil" and sync.consumableKey == lastFluid)

separateHydraulics = true
local hydraulicX, _, hydraulicZ = ADS_ServicePoints.getDrainPosition(vehicle, "hydraulicOil")
assert(hydraulicX ~= 0 and hydraulicZ ~= gearboxZ, "separate hydraulic tank has a side access point")
position[2] = {hydraulicX, 0, hydraulicZ}
request(1, "hydraulicOil")
assert(applied == 5 and lastFluid == "hydraulicOil" and sync.consumableKey == lastFluid)

position[2] = {0, 0, coolantZ}
request(1, "transmissionHydraulicOil")
assert(applied == 5, "a nearby coolant point cannot authorize a distant gearbox drain")
vehicle.spec_AdvancedDamageSystem.engineTemperature = 80
request(1, "coolant")
assert(applied == 5, "hot coolant drain is refused")
vehicle.spec_AdvancedDamageSystem.engineTemperature = 30
request(1, "coolant")
assert(applied == 6 and lastFluid == "coolant" and sync.consumableKey == lastFluid)

for _, fluid in ipairs(ADS_ServicePoints.DRAIN_KEYS) do
    local marker, drain = ADS_ServicePoints.getMarkerOffset(vehicle, fluid)
    assert(marker[2] > 0.9 and marker[2] > drain[2], fluid .. " marker is above the axle and drain")
end
local coolantMarker, coolantDrain = ADS_ServicePoints.getMarkerOffset(vehicle, "coolant")
assert(coolantMarker[3] < coolantDrain[3], "radiator marker sits back from the physical drain")
local hydraulicMarker, hydraulicDrain = ADS_ServicePoints.getMarkerOffset(vehicle, "hydraulicOil")
assert(math.abs(hydraulicMarker[1]) < math.abs(hydraulicDrain[1]), "hydraulic marker sits inward on the body")
motorMarker = {0, 1.4, 1}
local marker, drain = ADS_ServicePoints.getMarkerOffset(vehicle, key)
assert(marker == motorMarker and drain[2] == 0.6, "catalog marker can override display without moving the drain")
position[2] = {0, 2.9, 1}
assert(ADS_ServicePoints.isDrainWithinReach(vehicle, marker, unpack(position[2])))
request(1, key)
assert(applied == 6, "proximity to the marker alone does not authorize a drain")

print("ADS_ServicePointDrainTest: PASS")

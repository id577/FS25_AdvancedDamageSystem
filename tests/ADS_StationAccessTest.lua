-- Verify station refill access against the real workshop site and input routing.
g_currentModName = "ADS_TEST"
AdvancedDamageSystem = {}
FarmManager = {SPECTATOR_FARM_ID = 0}
FillType = {UNKNOWN = 0}
MathUtil = {vector2Length = function(x, z) return math.sqrt(x * x + z * z) end}
g_i18n = {getText = function(_, key) return key end, formatVolume = function(_, liters) return tostring(liters) end}
g_fillTypeManager = {getFillTypeTitleByIndex = function() return "Oil" end}
g_time = 0

function getWorldTranslation(node) return node.x, node.y, node.z end
function worldToLocal(node, x, y, z) return x - node.x, y - node.y, z - node.z end

local point = {sellTriggerNode = {x = 0, y = 0, z = 0}, vehicleShapesInRange = {}}
local building = {spec_workshop = {sellingPoint = point}, farmId = 0,
    getOwnerFarmId = function(self) return self.farmId end}
local permitted = true
g_currentMission = {
    placeableSystem = {placeables = {building}},
    vehicleSystem = {vehicles = {}},
    nodeToObject = {},
    accessHandler = {canPlayerAccess = function() return permitted end}
}

dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/workshop/ADS_Workshop.lua")
dofile("scripts/items/ADS_FieldServiceSkid.lua")

local Skid = ADS_FieldServiceSkid
local specKey = "spec_ADS_TEST.adsFieldServiceSkid"
local function vehicle(x)
    return {
        rootNode = {x = x, y = 0, z = 0},
        size = {width = 2, length = 2, height = 2},
        farmId = 1, speed = 0,
        getLastSpeed = function(self) return self.speed end,
        getOwnerFarmId = function(self) return self.farmId end
    }
end
local truck = vehicle(0)
truck[specKey] = {isDaily = true, fillers = {}}
truck.getPassengerSeatIndexByPlayer = function(self) return self.passengerSeat end
local skid = vehicle(10)
skid[specKey] = {}
local pickup = vehicle(10)
pickup.cargo = skid
pickup.getHasObjectMounted = function(self, object) return self.cargo == object end
skid.getDynamicMountObject = function(self) return pickup.cargo == self and pickup or nil end
Skid.getWorkshopStations()[truck] = true
Skid.getWorkshopStations()[skid] = true
g_currentMission.vehicleSystem.vehicles = {truck, skid, pickup}
g_currentMission.nodeToObject = {truckShape = truck, pickupShape = pickup, skidShape = skid}

local player = {
    farmId = 1, userId = 1, currentVehicle = truck,
    rootNode = {x = 0, y = 0, z = 0},
    getCurrentVehicle = function(self) return self.currentVehicle end,
    getIsInVehicle = function(self) return self.currentVehicle ~= nil end
}
assert(not Skid.canShopRefill(truck, player), "the truck's mobile workshop cannot supply itself in the field")
point.vehicleShapesInRange.truckShape = true
assert(Skid.canShopRefill(truck, player), "stopped Daily inside the public dealer")
truck.passengerSeat = 1
assert(not Skid.canShopRefill(truck, player), "passenger is refused")
truck.passengerSeat = nil
truck.lastSpeedReal = 0.001
assert(not Skid.canShopRefill(truck, player), "physical movement is detected before displayed speed settles")
truck.lastSpeedReal = nil
point.isEnabled = false
assert(not Skid.canShopRefill(truck, player), "a disabled shop is refused")
point.isEnabled = true
point.mobileWorkshop = true
assert(not Skid.canShopRefill(truck, player), "placeable mobile workshop is refused")
point.mobileWorkshop, point.ownWorkshop = false, true
building.farmId = 2
assert(not Skid.canShopRefill(truck, player), "another farm's workshop is refused")
building.farmId = 1
assert(Skid.canShopRefill(truck, player), "same-farm stationary workshop is eligible")
player.farmId = 2
assert(not Skid.canShopRefill(truck, player), "a refill cannot charge another farm's station")
player.farmId = 1
permitted = false
assert(not Skid.canShopRefill(truck, player), "vehicle access is still required")
permitted = true

player.currentVehicle = pickup
point.vehicleShapesInRange.truckShape = nil
point.vehicleShapesInRange.pickupShape = true
assert(Skid.canShopRefill(skid, player), "site trigger can see the carrier while the belted skid has no trigger entry")
pickup.cargo = nil
assert(not Skid.canShopRefill(skid, player), "an unrelated stopped pickup cannot operate the skid")
pickup.cargo = skid
pickup.speed = 2
assert(not Skid.canShopRefill(skid, player), "carrier movement prevents a refill")
pickup.speed = 0
player.currentVehicle = nil
assert(not Skid.canShopRefill(skid, player), "on-foot interaction has limited reach")
player.rootNode.x = 9
assert(Skid.canShopRefill(skid, player), "on foot beside a carried skid at the shop")
pickup.cargo = nil
point.vehicleShapesInRange.pickupShape = nil
point.vehicleShapesInRange.skidShape = true
assert(Skid.canShopRefill(skid, player), "on foot beside an unloaded skid in the workshop trigger")

Vehicle = {INPUT_CONTEXT_NAME = "vehicle"}
PlayerInputComponent = {INPUT_CONTEXT_NAME = "player"}
InputAction = {ADS_SKID_REFILL_FROM_BARREL = "cab", ADS_STATION_REFILL = "foot"}
GS_PRIO_HIGH = 2
g_localPlayer = player
local context, visible, opened = "player", false, nil
g_gui = {getIsGuiVisible = function() return visible end}
ADS_StationRefillDialog = {show = function(station) opened = station end}
local events = {}
g_inputBinding = {
    getContextName = function() return context end,
    registerActionEvent = function(_, action, component, callback)
        events[action] = {run = function() callback(component) end}
        return true, action
    end,
    setActionEventActive = function(_, action, active) events[action].active = active end,
    setActionEventText = function(_, action, label) events[action].label = label end,
    setActionEventTextVisibility = function() end,
    setActionEventTextPriority = function() end
}
local input = {player = player}
Skid.registerDriverAction(input, "player")
Skid.registerDriverAction(input, "vehicle")
Skid.updateDriverAction()
assert(events.foot.active and events.foot.label == "ads_station_refill_title", "on-foot action survives cab registration")
point.vehicleShapesInRange.skidShape = nil
events.foot.run()
assert(opened == nil, "leaving the workshop between prompt and click is refused")
point.vehicleShapesInRange.skidShape = true
point.vehicleShapesInRange.truckShape = true
truck.rootNode.x = 7
events.foot.run()
assert(opened == skid, "on-foot action opens the nearest eligible station")
truck.rootNode.x = 0

context, player.currentVehicle, opened = "vehicle", truck, nil
ADS_OilBarrels = {pallets = {}, PALLET_SPEC = "barrel", getPalletLiters = function() return 20 end}
Skid.updateDriverAction()
assert(events.cab.active and events.cab.label == "ads_station_refill_title", "cab action falls back to the shop")
events.cab.run()
assert(opened == truck, "cab action opens the Daily refill")

local barrel = vehicle(0)
barrel.barrel = {}
barrel.getFillUnitFillType = function() return 42 end
truck.getFillUnitSupportsFillType = function(_, index, fillType) return index == 2 and fillType == 42 end
truck.getFillUnitFillLevel = function() return 0 end
truck.getFillUnitFreeCapacity = function() return 10 end
ADS_OilBarrels.pallets[barrel] = true
local request
ADS_FieldServiceSkidFillEvent = {sendRequest = function(station, index, pallet) request = {station, index, pallet} end}
Skid.updateDriverAction()
assert(events.cab.label == "input_ADS_SKID_REFILL_FROM_BARREL", "a nearby barrel takes precedence")
opened = nil
events.cab.run()
assert(opened == nil and request[1] == truck and request[2] == 2 and request[3] == barrel,
    "cab action sends the usual barrel request when the barrel is usable")

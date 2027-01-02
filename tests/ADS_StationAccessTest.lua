dofile("scripts/ADS_Units.lua")
-- Verify station refill access against the real workshop site and input routing.
g_currentModName, g_currentModDirectory = "ADS_TEST", ""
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
dofile("scripts/items/ADS_BarrelPallet.lua")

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
for _, station in ipairs({truck, skid}) do
    station.spec_handToolHolders = {handToolHolders = {}}
    ADS_MobileServiceWorkshop.onRegistered(station)
    ADS_ServiceFluids.onRegistered(station)
end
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
local card, names = nil, 0
skid.getFullName = function() names = names + 1; return "SU-400" end
truck.getFullName = function() return "Daily" end
ADS_Hud = {showHandActionContext = function(...) card = {...} end,
    showDriverActionContext = function(...) card = {...} end}
Skid.registerDriverAction(input, "player")
Skid.registerDriverAction(input, "vehicle")
Skid.updateDriverAction()
assert(events.foot.active and events.foot.label == "ads_station_refill_title", "on-foot action survives cab registration")
assert(card[1] == "SU-400 · ads_ws_header_title" and card[3] == "foot" and card[4] == events.foot.label)
card = nil
Skid.updateDriverAction()
assert(card and names == 1, "resubmit the card between scans without resolving the station again")
card, visible = nil, true
Skid.updateDriverAction()
assert(not card and not events.foot.active)
visible = false
Skid.updateDriverAction()
assert(card and events.foot.active)
point.ownWorkshop = false
g_time = g_time + ADS_Config.FIELD_SERVICE_SKID.BARREL_SCAN_MS
Skid.updateDriverAction()
assert(card[1] == "SU-400 · ads_spec_workshop_dealer")
point.ownWorkshop = true
card, g_isDedicatedServer = nil, true
Skid.updateDriverAction()
assert(not card, "no local context on a dedicated host")
g_isDedicatedServer = false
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
ADS_OilBarrels = {pallets = {}, PALLET_SPEC = "spec_ADS_TEST.adsBarrelPallet"}
card = nil
Skid.updateDriverAction()
assert(events.cab.active and events.cab.label == "ads_station_refill_title", "cab action falls back to the shop")
assert(card[1] == "Daily · ads_ws_header_title" and card[3] == "cab" and card[4] == events.cab.label)
assert(not events.foot.active)
events.cab.run()
assert(opened == truck, "cab action opens the Daily refill")

-- The removable SU-400 is an implement, not a pallet on the pickup.
skid[specKey].isBed, skid.rootVehicle = true, pickup
context, player.currentVehicle, opened = "vehicle", pickup, nil
point.vehicleShapesInRange.skidShape, point.vehicleShapesInRange.pickupShape = nil, true
assert(not pickup:getHasObjectMounted(skid))
events.cab.run()
assert(opened == skid, "Super Duty driver's refill opens the attached body")
context, player.currentVehicle, opened = "player", nil, nil
events.foot.run()
assert(opened == skid, "on foot at the attached body in the same site")
context, player.currentVehicle, opened = "vehicle", truck, nil
skid[specKey].isBed, skid.rootVehicle = nil, nil
point.vehicleShapesInRange.skidShape, point.vehicleShapesInRange.pickupShape = true, nil

local barrel = vehicle(0)
barrel[ADS_OilBarrels.PALLET_SPEC] = {drums = {{present = true}}}
barrel.getFillUnitFillLevel = function() return 20 end
barrel.getFillUnitFillType = function() return 42 end
truck.getFillUnitSupportsFillType = function(_, index, fillType) return index == 2 and fillType == 42 end
truck.getFillUnitFillLevel = function() return 0 end
truck.getFillUnitFreeCapacity = function() return 10 end
ADS_OilBarrels.pallets[barrel] = true
local request
ADS_FieldServiceSkidFillEvent = {sendRequest = function(station, index, pallet) request = {station, index, pallet} end}
Skid.updateDriverAction()
assert(events.cab.label == "input_ADS_SKID_REFILL_FROM_BARREL", "a nearby barrel takes precedence")
assert(card[1] == "Oil · 10", "show only what fits, not all 20 litres on the pallet")
assert(card[2] == "images/icons/hud/hud_fuel_level.dds" and card[3] == "cab")
assert(card[4] == "ads_action_station_from_barrel", "shorten only the card title")
card, visible = nil, true
Skid.updateDriverAction()
assert(not events.cab.active and card == nil, "a menu suspends both the prompt and the binding")
visible = false
Skid.updateDriverAction()
assert(events.cab.active and card ~= nil)
ADS_Hud = nil
opened = nil
events.cab.run()
assert(opened == nil and request[1] == truck and request[2] == 2 and request[3] == barrel,
    "cab action sends the usual barrel request when the barrel is usable")

-- A third-party truck can expose just a workshop, with no FillUnit or holders.
local W, F = ADS_MobileServiceWorkshop, ADS_ServiceFluids
local workshopKey, fluidKey = "spec_ADS_TEST.adsMobileServiceWorkshop", "spec_ADS_TEST.adsServiceFluids"
local function xml(values)
    return {getValue = function(_, key, default)
        if values[key] ~= nil then return values[key] end
        return default
    end}
end
local van = vehicle(40)
van[workshopKey] = {}
van.xmlFile = xml({
    ["vehicle.adsMobileServiceWorkshop#node"] = vehicle(2).rootNode,
    ["vehicle.adsMobileServiceWorkshop#radius"] = 3,
    ["vehicle.adsMobileServiceWorkshop#lightCrane"] = true
})
W.onLoad(van)
W.onRegistered(van)
local site = {fieldServiceSkid = van}
assert(not Skid.isFluidStation(van) and not Skid.isStation(van))
assert(ADS_Workshop.isVehicleInSellingPoint(site, truck) and Skid.isWorkshopCraneReady(van))
assert(not ADS_Workshop.isVehicleInSellingPoint(site, pickup))
assert(not ADS_Workshop.isVehicleInSellingPoint(site, van))
van.speed = 10
assert(not ADS_Workshop.isVehicleInSellingPoint(site, truck) and not Skid.isWorkshopCraneReady(van))
van.speed = 0
W.onDelete(van)
assert(not ADS_Workshop.isVehicleInSellingPoint(site, truck))

-- A separate truck carries coolant and collects used oil. No fixed layout or locker is assumed.
local delivery = vehicle(21)
local outlet, filler = vehicle(20).rootNode, vehicle(0).rootNode
ADS_UsedFluids = {getFillTypeIndex = function(stream) assert(stream == "oil") return 99 end}
local waste = {parent = delivery, holderType = "ADSSKIDWASTE_OIL", activatable = {}}
local holder = {parent = delivery, holderType = "ADSSKIDGUN_COOLANT", activatable = {}}
local gun = {spec_tethered = {attachedHolder = holder}}
delivery.spec_handToolHolders = {handToolHolders = {holder, waste}}
delivery[fluidKey] = {}
delivery.xmlFile = xml({
    ["vehicle.adsServiceFluids.usedOil#fillUnitIndex"] = 3,
    ["vehicle.adsServiceFluids.usedOil#outlet"] = outlet,
    ["vehicle.adsServiceFluids.coolant#fillUnitIndex"] = 12,
    ["vehicle.adsServiceFluids.coolant#outlet"] = outlet,
    ["vehicle.adsServiceFluids.coolant#filler"] = filler
})
ADS_Canisters = {QUALITY_BY_FILL_UNIT_CONFIG = {"ORIGINAL"}}
g_fillTypeManager.getFillTypeIndexByName = function(_, name)
    if name == "ADS_COOLANT_ORIGINAL" then return 42 end
end
delivery.getFillUnits = function() return {[12] = {}, [3] = {}} end
delivery.getFillUnitSupportsFillType = function(_, index, fillType)
    return index == 12 and fillType == 42 or index == 3 and fillType == 99
end
delivery.getFillUnitFillLevel = function(_, index) assert(index == 12) return 0 end
delivery.getFillUnitFreeCapacity = truck.getFillUnitFreeCapacity
F.onLoad(delivery)
F.onRegistered(delivery)
assert(Skid.isFluidStation(delivery) and not Skid.getWorkshopStations()[delivery])
assert(not Skid.isStation(delivery) and not Skid.isWorkshopActive(delivery))
local source, node, tank = Skid.getToolSupply(gun)
assert(source == delivery and node == outlet and tank == 12)
assert(not holder.activatable:getIsActivatable())
local wasteSource, _, wasteIndex = Skid.getWasteToolSupply({spec_tethered = {attachedHolder = waste}})
assert(wasteSource == delivery and wasteIndex == 3)
player.currentVehicle, request = delivery, nil
Skid.updateDriverAction()
events.cab.run()
assert(request[1] == delivery and request[2] == 4 and request[3] == barrel)
delivery.isServer = true
ToolType = {UNDEFINED = 0}
ADS_ServiceMaterial = {transferCost = function(_, target, liters) assert(target == delivery and liters == 10) end}
barrel.addFillUnitFillLevel = function(_, _, index, liters) assert(index == 1) return liters end
delivery.addFillUnitFillLevel = function(_, _, index, liters) assert(index == 12) return liters end
assert(Skid.fillFromBarrel(delivery, player, 1, barrel) == 0)
assert(Skid.fillFromBarrel(delivery, player, 4, barrel) == 10)
F.onDelete(delivery)
request = nil
events.cab.run()
assert(request == nil)

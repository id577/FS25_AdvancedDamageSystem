dofile("scripts/ADS_Units.lua")
-- Tips about equipment shown on foot, cold starts, the diesel can and the
-- components of working seeders and headers. Runs the production tutorial.
local assertions = 0
local function equal(actual, expected, message)
    assertions = assertions + 1
    assert(actual == expected, message .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end
math.clamp = function(v, a, b) return math.min(math.max(v, a), b) end
MotorState = {OFF = 0, ON = 1}
WeatherType = {}
addModEventListener = function() end
getWorldTranslation = function(node) return node.x, 0, 0 end
dofile("scripts/ADS_Config.lua")

local shown, currentVehicle, parked, held, powerRequired, stations, boundsCalls
ADS_Hud = {showNotification = function(message, _, title)
    shown[#shown + 1] = {message = message, title = title}
    return true
end}
ADS_Main = {hud = {notificationPanel = {}, setNotification = function() return true end}}
ADS_WelcomeDialog = {show = function() return true end}
g_i18n = {getText = function(_, key) return key end}
g_gui = {getIsGuiVisible = function() return false end}
ADS_Config.saveTutorialSettings = function() return true end
ADS_Config.TUTORIAL.BY_THE_WAY_INTERVAL = 0
ADS_Config._tutorialSettingsLoaded = true
ADS_Canisters = {isParked = function(object) return parked[object] == true end}
ADS_OilBarrels = {}
ADS_BarrelPallet = {getDrums = function(object) return object.drums end}
ADS_FieldServiceSkid = {getWorkshopStations = function() return stations end}
ADS_MainsCord = {
    isPowerRequired = function() return powerRequired end,
    getOutlet = function(object) return object.outlet end,
    getHolder = function(object) return object.holder end
}
ADS_VehicleToolBox = {
    getHeldItem = function() if held ~= nil then return held, nil, held.mode or "hands" end end,
    getItemKind = function(item) return item.kind end,
    isEligible = function(vehicle) return vehicle.toolBox == true end
}
ADS_Utils = {getDistanceToVehicleBounds = function(vehicle, x)
    boundsCalls = boundsCalls + 1
    return math.abs(vehicle.rootNode.x - x)
end}
ADS_VehicleState = {getFuelLevelRatio = function(vehicle) return vehicle.fuel or 1 end}
ADS_VehicleProfile = {getEngineFuelType = function(vehicle) return vehicle.fuelType end}
ADS_VehiclePerformance = {
    getEffectRuntime = function(vehicle) return vehicle.starter end,
    getColdStartDeficit = function(vehicle) return vehicle.deficit or 0, vehicle.fuelType == "diesel" end
}
ADS_Components = {getSystemComponentCount = function() return 1 end}
ADS_Consumables = {
    getLowestSupportedLubricationLevel = function() return 1, false end,
    hasMaintenanceViolation = function() return false end,
    isConsumableApplicable = function() return false end
}
ADS_Factors = {get = function() return 0 end}
ADS_ImplementState = {isSupportedImplement = function(object) return object.spec_AdvancedDamageSystemImplement ~= nil end}
AdvancedDamageSystem = {
    getUEYItem = function() return nil end,
    getIsElectricVehicle = function() return false end,
    getVehicleCapability = function() return false end,
    hasCVTTransmission = function() return false end
}
ADS_Leasing = {isLeasedVehicle = function() return false end}
dofile("scripts/ADS_Tutorial.lua")

local function object(x, fields)
    local result = fields or {}
    result.rootNode = {x = x}
    result.getOwnerFarmId = function(self) return self.farmId or 1 end
    return result
end
local function fresh(messageId)
    shown, parked, held, powerRequired, stations, boundsCalls = {}, {}, nil, true, {}, 0
    currentVehicle = nil
    ADS_MainsCord.appliances, ADS_OilBarrels.pallets = {}, {}
    g_localPlayer = {farmId = 1, rootNode = {x = 0}, getCurrentVehicle = function() return currentVehicle end}
    g_currentMission = {hud = {isVisible = true}, getIsClient = function() return true end,
        vehicleSystem = {vehicles = {}}}
    for id in pairs(ADS_Config.TUTORIAL.MESSAGES) do ADS_Config.TUTORIAL.MESSAGES[id] = id ~= messageId end
    ADS_Tutorial:loadMap()
    ADS_Tutorial.messageDowntime = 0
end
local function tick(expected, message)
    ADS_Tutorial:update(1000)
    equal(ADS_Tutorial.isSuspended, false, "no error: " .. message)
    equal(#shown, expected, message)
end

-- Every new message starts unshown and is stored in the player's profile.
for _, id in ipairs({"COLD_START", "EQUIPMENT_POWER", "DISPENSER_BATTERY", "DRAIN_CART_BATTERY",
    "EQUIPMENT_MOUNTING",
    "DRUMS_AND_CANISTERS", "TOOL_STORAGE", "MOBILE_WORKSHOP", "SEEDER_COMPONENTS", "HEADER_COMPONENTS", "MOWER_COMPONENTS"}) do
    equal(ADS_Config.TUTORIAL.MESSAGE_DEFAULTS[id], false, "default of " .. id)
end

-- Equipment power.
fresh("EQUIPMENT_POWER")
local heater = object(4)
ADS_MainsCord.appliances[heater] = true
tick(0, "distant appliance")
heater.rootNode.x, heater.farmId = 2, 2
tick(0, "another farm's appliance")
heater.farmId, heater.outlet = 1, {}
tick(0, "plugged appliance")
heater.outlet, heater.holder = nil, {}
tick(0, "cord already in the hands")
heater.holder, powerRequired = nil, false
tick(0, "power setting off")
powerRequired, parked[heater] = true, true
tick(0, "stored appliance")
parked[heater], currentVehicle = nil, object(0)
tick(0, "seated player")
currentVehicle = nil
tick(1, "own unplugged appliance nearby")
equal(shown[1].message, "ads_tutorial_equipment_power_message", "power text")
equal(ADS_Config.TUTORIAL.MESSAGES.EQUIPMENT_POWER, true, "power tip is learned")
ADS_Tutorial.messageDowntime = 0
tick(1, "power tip does not repeat")

-- Battery capacity advice follows the gun input even if equipment power was already learned.
fresh("DISPENSER_BATTERY")
ADS_OilBarrels.DISPENSER_SPEC = "dispenser"
local standard = object(2, {dispenser = {}})
local battery = object(1, {dispenser = {chargeAh = 0}})
ADS_MainsCord.appliances[battery] = true
tick(0, "battery dispenser proximity alone")
ADS_Tutorial:onDispenserBatteryInteraction(standard)
equal(#shown, 0, "standard dispenser interaction")
powerRequired = false
ADS_Tutorial:onDispenserBatteryInteraction(battery)
equal(#shown, 0, "battery dispenser with power disabled")
powerRequired = true
g_currentMission.hud.isVisible = false
ADS_Tutorial:onDispenserBatteryInteraction(battery)
equal(ADS_Config.TUTORIAL.MESSAGES.DISPENSER_BATTERY, false, "hidden HUD does not learn the tip")
g_currentMission.hud.isVisible = true
ADS_Tutorial:onDispenserBatteryInteraction(battery)
equal(#shown, 1, "battery dispenser interaction")
equal(shown[1].message, "ads_tutorial_dispenser_battery_message", "battery dispenser text")
equal(ADS_Config.TUTORIAL.MESSAGES.DISPENSER_BATTERY, true, "battery dispenser tip is learned")
ADS_Tutorial.messageDowntime = 0
ADS_Tutorial:onDispenserBatteryInteraction(battery)
equal(#shown, 1, "battery dispenser tip does not repeat")

-- The OD-65 learns its own tip from pump input.
fresh("DRAIN_CART_BATTERY")
ADS_PumpBattery = {getSpec = function(cart) return cart.battery end}
local standardCart = object(2)
local batteryCart = object(1, {battery = {chargeAh = 0}})
ADS_MainsCord.appliances[batteryCart] = true
tick(0, "battery drain cart proximity alone")
ADS_Tutorial:onDrainCartBatteryInteraction(standardCart)
equal(#shown, 0, "standard drain cart interaction")
powerRequired = false
ADS_Tutorial:onDrainCartBatteryInteraction(batteryCart)
equal(#shown, 0, "battery drain cart with power disabled")
powerRequired = true
g_currentMission.hud.isVisible = false
ADS_Tutorial:onDrainCartBatteryInteraction(batteryCart)
equal(ADS_Config.TUTORIAL.MESSAGES.DRAIN_CART_BATTERY, false, "hidden HUD does not learn the drain cart tip")
g_currentMission.hud.isVisible = true
ADS_Tutorial:onDrainCartBatteryInteraction(batteryCart)
equal(#shown, 1, "battery drain cart interaction")
equal(shown[1].message, "ads_tutorial_drain_cart_battery_message", "battery drain cart text")
equal(shown[1].title, "ads_tutorial_drain_cart_battery_title", "battery drain cart title")
equal(ADS_Config.TUTORIAL.MESSAGES.DRAIN_CART_BATTERY, true, "battery drain cart tip is learned")
ADS_Tutorial.messageDowntime = 0
ADS_Tutorial:onDrainCartBatteryInteraction(batteryCart)
equal(#shown, 1, "battery drain cart tip does not repeat")

-- The drum registry also holds canisters and parts pallets.
fresh("DRUMS_AND_CANISTERS")
local pallet = object(1)
ADS_OilBarrels.pallets[pallet] = true
tick(0, "canister in the drum registry")
pallet.drums = {}
tick(1, "own drum pallet nearby")

-- Tool storage scans vehicles only with a storable item in the hands.
fresh("TOOL_STORAGE")
local tractor = object(2, {toolBox = true})
g_currentMission.vehicleSystem.vehicles[1] = tractor
tick(0, "empty hands")
held = {}
tick(0, "item that does not fit")
held = {kind = "filter", mode = "tool"}
tick(0, "ordinary hand tool")
equal(boundsCalls, 0, "no vehicle checked without a storable item")
held = {kind = "filter"}
tractor.rootNode.x = 5
tick(0, "vehicle too far")
tractor.rootNode.x = 2
tick(1, "storable item beside own vehicle")

-- Mobile workshop: on foot within 5 m or in the driver's seat.
fresh("MOBILE_WORKSHOP")
local station = object(6)
stations[station] = true
tick(0, "distant station")
currentVehicle = object(0)
tick(0, "driving another vehicle")
currentVehicle = station
tick(1, "driving the Daily")
fresh("MOBILE_WORKSHOP")
stations[object(4.5)] = true
tick(1, "station nearby on foot")
fresh("NEEDS_REPAIR")
stations[object(1)] = true
tick(0, "learned equipment tips stay quiet")

-- Cold start and low fuel in the seat.
local function drive(messageId, isServer)
    fresh(messageId)
    currentVehicle = object(0, {
        isServer = isServer, running = false, fuelType = "diesel",
        spec_AdvancedDamageSystem = {adsVehicleCapabilities = {}, consumables = {}, engineTemperature = 0},
        getIsADSExcluded = function() return false end,
        getIsMotorStarted = function(self) return self.running end,
        getMotorState = function(self) return self.running and MotorState.ON or MotorState.OFF end,
        getLastSpeed = function() return 0 end,
        getFullName = function() return "tractor" end,
        hasBreakdown = function() return false end,
        hasEffect = function(self, id) return self.hardStart and id == "ENGINE_HARD_START_MODIFIER" end
    })
    return currentVehicle
end
local vehicle = drive("COLD_START", false)
tick(0, "warm diesel")
vehicle.deficit, vehicle.fuelType = 3, "petrol"
tick(0, "cold petrol engine")
vehicle.fuelType, vehicle.starter = "diesel", {status = "CRANKING"}
tick(0, "cranking already")
vehicle.starter = nil
tick(1, "cold diesel on a remote client")
equal(shown[1].message, "ads_tutorial_cold_start_message", "cold start text")
vehicle = drive("HARD_START", false)
vehicle.hardStart, vehicle.deficit = true, 3
tick(0, "cold is not a weak battery or a fault")
vehicle.deficit = 0
tick(1, "hard start of a warm engine")
vehicle = drive("LOW_FUEL", false)
vehicle.running, vehicle.fuel = true, 0.1
tick(1, "low diesel")
equal(shown[1].message, "ads_tutorial_low_fuel_message\n\nads_tutorial_low_fuel_diesel_can", "diesel can advice")
vehicle = drive("LOW_FUEL", false)
vehicle.running, vehicle.fuel, vehicle.fuelType = true, 0.1, "methane"
tick(1, "low methane")
equal(shown[1].message, "ads_tutorial_low_fuel_message", "no can advice for other fuels")

-- Components: only while the implement works, and only where its state is simulated.
for _, case in ipairs({{"SEEDER_COMPONENTS", "seeding", "sowingAreaActive", true},
    {"MOWER_COMPONENTS", "mower", "mowerLoad", 0.5},
    {"HEADER_COMPONENTS", "header", "headerHarvestLoad", 0.5}}) do
    local id, capability, field, working = unpack(case)
    local implement = object(0, {spec_AdvancedDamageSystemImplement = {
        implementCapabilities = {[capability] = {}}, operatingState = {}}})
    local function attach(isServer)
        local carrier = drive(id, isServer)
        carrier.running = true
        carrier.getAttachedImplements = function() return {{object = implement}} end
    end
    attach(true)
    tick(0, id .. " idle")
    implement.spec_AdvancedDamageSystemImplement.operatingState[field] = working
    tick(1, id .. " working")
    attach(false)
    tick(0, id .. " on a remote client")
end

-- Installed equipment is discovered before the player knows to equip the
-- wrench. An existing installation on a remote client needs no purchase event.
fresh("EQUIPMENT_MOUNTING")
dofile("scripts/items/ADS_WallMount.lua")
dofile("scripts/items/ADS_PowerOutlet.lua")
PlaceablePropertyState = {OWNED = 1}
g_currentMission.accessHandler = {canPlayerAccess = function() return true end}
g_localPlayer.getIsInVehicle = function() return currentVehicle ~= nil end
local side, visible, checks = 1, false, 0
worldToLocal = function() return 0, 0, side end
local control = {x = 4}
local unit = object(6, {adsWallMount = {}, propertyState = PlaceablePropertyState.OWNED,
    isServer = false, getIsSynchronized = function() return true end})
ADS_WallMount.canSeeControl = function(item, player, node)
    assert(item == unit and player == g_localPlayer and node == control)
    checks = checks + 1
    return visible
end
local getText = g_i18n.getText
g_i18n.getText = function(self, key)
    if key == "ads_tutorial_equipment_mounting_message" then return "Wrench: %s" end
    return getText(self, key)
end
tick(0, "no installed equipment")
ADS_WallMount.instances[unit] = {node = control}
tick(0, "control out of reach")
control.x, unit.farmId = 2, 2
tick(0, "another farm's installation")
unit.farmId, side = 1, -1
tick(0, "wrong side of the wall")
side, currentVehicle = 1, object(0)
tick(0, "seated beside the heater")
equal(checks, 0, "no sight checks for ineligible players or equipment")
currentVehicle = nil
tick(0, "control behind an obstacle")
visible, ADS_Tutorial.messageDowntime = true, 2000
tick(0, "cooldown blocks advice")
control.x = 5
tick(0, "leaving during cooldown does not queue a tip")
control.x = 2
tick(1, "near an accessible control without the wrench")
equal(shown[1].title, "ads_tutorial_equipment_mounting_title", "dismantling title")
equal(shown[1].message, "Wrench: ads_wallMount_pack", "uses the actual action label")
equal(ADS_Config.TUTORIAL.MESSAGES.EQUIPMENT_MOUNTING, true, "learned on display")
local learnedChecks = checks
ADS_Tutorial.messageDowntime = 0
tick(1, "no repeat")
equal(checks, learnedChecks, "learned tip stops checking controls")

-- Learning the shared message at either target suppresses the other.
ADS_WallMount.instances[unit] = nil
ADS_WallMount.packages[object(2, {adsInstallationBox = {}})] = true
ADS_InstallationBox = {getTutorialControlNode = function() error("learned hint must not poll boxes") end}
tick(1, "an installation encountered first also teaches box handling")
for _, packageField in ipairs({"adsHeaterDelivery", "adsInstallationBox"}) do
    fresh("EQUIPMENT_MOUNTING")
    local box = object(2, {[packageField] = {node = {x = 2}}})
    local boxChecks, accessible = 0, false
    local packageModule = {getTutorialControlNode = function(item, player)
        assert(item == box and player == g_localPlayer)
        boxChecks = boxChecks + 1
        if accessible then return item[packageField].node end
    end}
    ADS_HeaterDelivery = packageField == "adsHeaterDelivery" and packageModule or nil
    ADS_InstallationBox = packageField == "adsInstallationBox" and packageModule or nil
    ADS_WallMount.packages = {}
    tick(0, "no packages nearby")
    ADS_WallMount.packages[box] = true
    currentVehicle = object(0)
    tick(0, "seated beside the box")
    equal(boxChecks, 0, "no package checks while seated")
    currentVehicle = nil
    tick(0, "box cannot be reached")
    accessible, ADS_Tutorial.messageDowntime = true, 2000
    tick(0, "cooldown blocks installation advice")
    accessible = false
    tick(0, "leaving the box during cooldown does not queue a tip")
    accessible = true
    tick(1, "accessible box on foot without the wrench")
    equal(shown[1].title, "ads_tutorial_equipment_mounting_title", "installation title")
    equal(shown[1].message, "Wrench: ads_wallMount_pack", "same combined text at a box")
    equal(ADS_Config.TUTORIAL.MESSAGES.EQUIPMENT_MOUNTING, true, "installation tip learned on display")
    local learnedBoxChecks = boxChecks
    ADS_Tutorial.messageDowntime = 0
    ADS_WallMount.instances[unit] = {node = control}
    tick(1, "a box encountered first also teaches removal")
    ADS_WallMount.instances[unit] = nil
    equal(boxChecks, learnedBoxChecks, "learned installation tip stops checking boxes")
    equal(checks, learnedChecks, "learned installation tip also stops checking installed controls")
end

print(string.format("ADS equipment tutorial: %d assertions passed", assertions))

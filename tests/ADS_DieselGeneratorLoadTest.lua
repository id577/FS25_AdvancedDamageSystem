-- Server-side DG7500 estimates using real cord, gun and heater states.
g_currentModName, g_currentModDirectory, g_time = "ADS", "", 100
math.clamp = function(x, low, high) return math.max(low, math.min(high, x)) end
AdvancedDamageSystem = {isFiniteNumber = function(v) return type(v) == "number" and math.abs(v) < math.huge end}
g_currentMission = {getIsServer = function() return true end}
function getWorldTranslation(node) return node.x, 0, 0 end
function entityExists(node) return node ~= nil end
ADS_ServicePoints = {
    getHeaterSocketOffset = function() return 0 end,
    getOffsetPosition = function(vehicle) return getWorldTranslation(vehicle.rootNode) end
}
ADS_VehicleProfile = {hasEngineBlockHeater = function(vehicle) return vehicle.fitted end}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Thermal.lua")
dofile("scripts/items/ADS_HandTools.lua")
dofile("scripts/items/ADS_OilDispenser.lua")
dofile("scripts/items/ADS_PushCart.lua")
dofile("scripts/items/ADS_PowerOutlet.lua")
dofile("scripts/items/ADS_PumpBattery.lua")
dofile("scripts/items/ADS_MainsCord.lua")
dofile("scripts/items/ADS_DieselGenerator.lua")

local Outlet, Cord, DG = ADS_PowerOutlet, ADS_MainsCord, ADS_DieselGenerator
local function near(value, expected)
    assert(math.abs(value - expected) < 1e-8, tostring(value) .. " expected " .. expected)
end
local function socket()
    local node = {x = 0}
    local outlet = {isServer = true, rootNode = node, adsPowerOutlet = {node = node}}
    Outlet.onFinalizePlacement(outlet)
    return outlet
end
local function appliance(outlet, name)
    local node = {x = 1}
    local cart = {isServer = true, rootNode = node, getFullName = function() return name end,
        ["spec_ADS.adsMainsCord"] = {cordOutlet = node, plugPoint = node}}
    local tool = {isServer = true, getIsHeld = function() return true end}
    local holder = {parent = cart, getSpawnedHandTool = function() return tool end}
    tool.spec_tethered = {attachedHolder = holder}
    cart.spec_handToolHolders = {handToolHolders = {holder}}
    Cord.setEnds(cart, nil, outlet)
    return cart, tool
end

local a, b = socket(), socket()
near(DG.getLoadKW(a, b), 0)
near(DG.getFuelUseLiters(false, 7, 2), 0)
near(DG.getFuelUseLiters(true, 0, 2), 1)
near(DG.getFuelUseLiters(true, 7, 1), 2.25)
near(DG.getFuelRateLph(true, 8), 2.25)
near(DG.getFuelUseLiters(true, 2, -1), 0)

-- A requested pour and an occupied socket alone never run a pump.
local dispenser, nozzle = appliance(a, "FD-200")
local gun = {pourRequested = true}
nozzle[ADS_OilBarrels.GUN_SPEC] = gun
dispenser[ADS_OilBarrels.DISPENSER_SPEC] = {}
near(Outlet.getLoadKW(a), 0)
gun.isPouring = true
near(Outlet.getLoadKW(a), 0.55)
near(DG.getLoadKW(a, a), 0.55)
gun.pourStationSource = true
near(Outlet.getLoadKW(a), 0)
gun.pourStationSource = nil

local drain, waste = appliance(b, "OD-65")
drain["spec_ADS.adsPushCart"] = {gunHoseStart = 1}
local pump = {}
waste[ADS_OilBarrels.GUN_SPEC] = pump
near(Outlet.getLoadKW(b), 0)
pump.isPouring, pump.wastePump = true, {expiresAt = g_time + 200}
near(DG.getLoadKW(a, b), 0.92)
near(DG.getFuelUseLiters(true, DG.getLoadKW(a, b), 0.5), 0.365)
pump.wasteTaking = true
near(Outlet.getLoadKW(b), 0)
pump.wasteTaking, g_time = false, pump.wastePump.expiresAt
near(Outlet.getLoadKW(b), 0)
Cord.setEnds(drain, nil, nil)

-- Actual air use and a short receiver refill. No client sound or HUD.
local compressor, blower = appliance(b, "AC-100")
blower["spec_ADS.adsHandTools"] = {toolKind = "airBlower"}
near(Outlet.getLoadKW(b), 0)
assert(adsHandTools.setAirBlowerActiveServer(blower, true))
near(DG.getLoadKW(a, b), 2.05)
assert(adsHandTools.setAirBlowerActiveServer(blower, false))
g_time = g_time + ADS_Config.HAND_TOOLS.AIR_GUN.MOTOR_RUN_ON_MS - 1
near(Outlet.getLoadKW(b), 1.5)
g_time = g_time + 1
near(Outlet.getLoadKW(b), 0)
Cord.setEnds(compressor, nil, nil)

-- Vehicle heating uses a separate lead, even when appliances need no mains.
local spec = {engineBlockHeater = {source = b}, rawEngineTemperature = 5, testLabThermalOverrides = {ambient = 0}}
local tractor = {isServer = true, rootNode = {x = 5}, fitted = true, spec_AdvancedDamageSystem = spec,
    getFullName = function() return "Tractor" end, getIsADSExcluded = function() return false end,
    getIsMotorStarted = function(self) return self.running end, getLastSpeed = function() return 0 end}
b.adsPowerOutlet.vehicle = tractor
near(Outlet.getLoadKW(b), 1.5)
ADS_Config.ELECTRICAL.EQUIPMENT_NEEDS_POWER = false
near(DG.getLoadKW(a, b), 1.5)
ADS_Config.ELECTRICAL.EQUIPMENT_NEEDS_POWER = true
spec.rawEngineTemperature = 41
near(Outlet.getLoadKW(b), 0)
spec.rawEngineTemperature = 40
near(Outlet.getLoadKW(b), 0.3)
spec.testLabThermalOverrides.ambient = 40
near(Outlet.getLoadKW(b), 0)
spec.testLabThermalOverrides.ambient = 0
tractor.running = true
near(Outlet.getLoadKW(b), 0)
tractor.running = false
spec.engineBlockHeater.source = a
near(Outlet.getLoadKW(b), 0)
spec.engineBlockHeater.source = b

local report, command = {}, nil
function addConsoleCommand(name, _, handler)
    if name == "ads_generatorLoad" then command = handler end
end
dofile("scripts/ADS_ConsoleCommands.lua")
local output = print
print = function(line) report[#report + 1] = line end
local commands = AdvancedDamageSystem.ConsoleCommands
commands[command](commands)
print = output
assert(#report == 3 and report[3]:find("0.850 kW", 1, true))
assert(gun.isPouring and spec.rawEngineTemperature == 40)
dispenser.rootNode.x = 10
near(Outlet.getLoadKW(a), 0)
dispenser.rootNode.x = 1
a.isServer = false
near(Outlet.getLoadKW(a), 0)
a.isServer = true
Cord.setEnds(dispenser, nil, nil)
near(Outlet.getLoadKW(a), 0)
print("Generator load and fuel estimates passed")

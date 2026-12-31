-- The dispenser trolley's pump runs only on mains: gun start, running pour, hint
-- and drum targets, and the feedback range of its event.
-- Run: python tests/run_tests.py ADS_OilDispenserPowerTest.lua
g_currentModName, g_currentModDirectory = "ADS_TEST", ""
Utils = {overwrittenFunction = function(original) return original end, appendedFunction = function(original) return original end}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/items/ADS_OilDispenser.lua")

local Oil = ADS_OilBarrels
local FEEDBACK = Oil.GUN_FEEDBACK
g_server, g_time = {}, 1
g_i18n = {getText = function(_, key) return key end}
local shown
g_currentMission = {showBlinkingWarning = function(_, text) shown = text end}

local info = {consumableKey = "engineOil", tier = "ORIGINAL"}
local tractor = {spec_AdvancedDamageSystem = {}}
local pallet = {spec_AdvancedDamageSystem = nil}
local target, drumIndex = tractor, nil
local poured = 0
ADS_Canisters = {
    FEEDBACK = {},
    getFluidInfo = function() return info end,
    getContentInfo = function() return info end,
    findPourTarget = function() return target, drumIndex end,
    getPourBlockReason = function() return nil end,
    getPourPointBlockReason = function() return nil end,
    getPourAccessBlockReason = function() return nil end,
    isPourTargetEngineRunning = function() return false end,
    getMissingPourTargetReason = function() return nil end,
    getPourHintText = function() return "pour" end,
    getDrumPourHint = function() return "pour drum" end,
    getDrumPourFeedback = function() return nil end,
    showDrumPourBlock = function() return false end,
    pourIntoVehicle = function(_, _, _, _, _, liters) poured = poured + liters return liters, liters end,
    syncPourLog = function() end
}
ADS_Consumables = {
    getFluidServiceKey = function(_, key) return key end,
    getConsumableState = function() return {} end,
    getFluidRoomLiters = function() return 10, 20, 0.5 end,
    raiseDirty = function() end
}

local liters = 100
local trolley = {[Oil.DISPENSER_SPEC] = {fillUnitIndex = 1},
    getFillUnitFillLevel = function() return liters end, getFillUnitFillType = function() return 11 end}
Oil.getGunTrolley = function() return trolley end
local player = {}
g_localPlayer = player
local gun = {[Oil.GUN_SPEC] = {dirtyFlag = 1}, getCarryingPlayer = function() return player end,
    raiseDirtyFlags = function() end, raiseActive = function() end}
local spec = gun[Oil.GUN_SPEC]
assert(Oil.isGun(gun))

local powered = false
ADS_MainsCord = {getIsPowered = function(vehicle) assert(vehicle == trolley) return powered end}

-- Not plugged in: no pour from either end, one clear message.
Oil.requestGunPourStart(gun)
assert(not spec.pourRequested and not spec.isPouring and shown == "ads_pump_noPower")
shown = nil
assert(not Oil.startGunPourServer(player, gun, tractor) and shown == "ads_pump_noPower", "the server checks it itself")
local action, _, notice = Oil.getGunPourHint(gun)
assert(action == nil and notice == "ads_pump_noPower")
target, drumIndex, shown = pallet, 1, nil
Oil.requestGunPourStart(gun)
assert(not spec.isPouring and shown == "ads_pump_noPower", "a drum target needs the pump too")
assert(Oil.getGunDrumBlock(gun, player, 11, liters, trolley, pallet, 1) == FEEDBACK.NO_POWER)
target, drumIndex = nil, nil
action, _, notice = Oil.getGunPourHint(gun)
assert(notice == nil, "no warning while nothing is aimed at")

-- An empty trolley keeps its own message.
target, liters, shown = tractor, 0, nil
Oil.requestGunPourStart(gun)
assert(shown == "ads_oil_gun_no_barrel")
liters = 100

-- Plugged in (or the power setting is off): pours, and stops when unplugged.
powered, shown = true, nil
assert(Oil.getGunPourHint(gun) == "pour")
Oil.requestGunPourStart(gun)
assert(spec.isPouring and shown == nil)
Oil.updateGunPourServer(gun, 100)
assert(poured > 0)
powered = false
local before = poured
Oil.updateGunPourServer(gun, 100)
assert(not spec.isPouring and poured == before and shown == "ads_pump_noPower", "unplugging ends the pour")

-- The event sends the feedback in 4 bits.
for _, code in pairs(FEEDBACK) do assert(code <= 15) end

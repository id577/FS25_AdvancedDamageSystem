-- Waste pallet lifting limits, including vanilla access and ordinary pallets.
-- Run: node tmp/lua-check/run-lua.js tests/ADS_BarrelCarryTest.lua
g_currentModName, g_currentModDirectory = "ADS_TEST", ""
FillType = {UNKNOWN = 0}
g_fillTypeManager = {getFillTypeIndexByName = function(_, name)
    return name == "ADS_USED_OIL" and 1 or 2
end}
dofile("scripts/ADS_Config.lua")
dofile("scripts/items/ADS_UsedFluids.lua")
dofile("scripts/items/ADS_BarrelPallet.lua")

local registered = {}
SpecializationUtil = {registerOverwrittenFunction = function(_, name, callback)
    registered[name] = callback
end}
ADS_BarrelPallet.registerOverwrittenFunctions({})
local canPickUp = registered.getCanBePickedUp
assert(canPickUp ~= nil, "lifting gate must be registered")
assert(ADS_Config.USED_FLUIDS.MAX_CARRY_MASS_KG == 100, "100 kg default")

local player = {}
local pallet = {customEnvironment = g_currentModName,
    ["spec_ADS_TEST.adsBarrelPallet"] = {}, mass = 0.045, fillType = 1,
    getFillUnitSupportsFillType = function(self, _, fillType) return self.fillType == fillType end,
    getTotalMass = function(self) return self.mass end}
local allowed = true
local function vanilla(object, byPlayer)
    assert(object == pallet and byPlayer == player, "preserve vanilla arguments")
    return allowed
end

for _, fillType in ipairs({1, 2}) do
    pallet.fillType = fillType
    for _, mass in ipairs({0.045, 0.099999, 0.1}) do
        pallet.mass = mass
        assert(canPickUp(pallet, vanilla, player), "waste at or below 100 kg is liftable")
    end
    for _, mass in ipairs({0.100001, 0.15, 0.2, 0.4}) do
        pallet.mass = mass
        assert(not canPickUp(pallet, vanilla, player), "waste above 100 kg is blocked")
    end
end

pallet.mass, allowed = 0.045, false
assert(not canPickUp(pallet, vanilla, player), "vanilla access denial is preserved")
pallet.fillType, pallet.mass, allowed = 3, 0.15, true
assert(canPickUp(pallet, vanilla, player), "fresh fluid pallets keep vanilla rules")
allowed = false
assert(not canPickUp(pallet, vanilla, player), "ordinary pallets also preserve access denial")

allowed, pallet.fillType, pallet.mass = true, 1, 0.075
ADS_Config.USED_FLUIDS.MAX_CARRY_MASS_KG = 70
assert(not canPickUp(pallet, vanilla, player), "limit comes from the balance config")

-- Canister, battery and filter carriers share the waste-drum cap while
-- keeping native access checks and loose-item behavior.
dofile("scripts/items/ADS_ConsumablePack.lua")
ADS_ConsumablePack.registerOverwrittenFunctions({})
local canCarryPack = registered.getCanBePickedUp
assert(canCarryPack ~= nil and canCarryPack ~= canPickUp, "consumable pack lifting gate is registered")
ADS_Config.USED_FLUIDS.MAX_CARRY_MASS_KG = 100
for _, kind in ipairs({"motorOil", "uttoOil", "coolant", "battery", "airFilter"}) do
    pallet = {
        ["spec_ADS_TEST.adsConsumablePack"] = {isPallet = true, targetId = kind},
        getTotalMass = function(self) return self.mass end
    }
    allowed = true
    for _, mass in ipairs({0.020, 0.099999, 0.1}) do
        pallet.mass = mass
        assert(canCarryPack(pallet, vanilla, player), kind .. " at or below 100 kg is carryable")
    end
    for _, mass in ipairs({0.100001, 0.15, 0.4}) do
        pallet.mass = mass
        assert(not canCarryPack(pallet, vanilla, player), kind .. " above 100 kg is blocked")
    end
    pallet.mass, allowed = 0.02, false
    assert(not canCarryPack(pallet, vanilla, player), "native denial still blocks " .. kind)
    pallet.mass, allowed = 0.075, true
    ADS_Config.USED_FLUIDS.MAX_CARRY_MASS_KG = 70
    assert(not canCarryPack(pallet, vanilla, player), "shared cap changes apply to " .. kind)
    ADS_Config.USED_FLUIDS.MAX_CARRY_MASS_KG = 100
    pallet["spec_ADS_TEST.adsConsumablePack"].isPallet = false
    pallet.mass = 0.15
    assert(canCarryPack(pallet, vanilla, player), "loose items retain their native pickup rules")
end
print("ADS_BarrelCarryTest: passed")

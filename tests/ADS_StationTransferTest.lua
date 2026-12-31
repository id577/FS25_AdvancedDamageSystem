-- Use the native holder mapping and the same logical slot sent by the HUD.
local world = dofile("tests/ADS_DrumFixture.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/items/ADS_FieldServiceSkid.lua")
dofile("scripts/items/ADS_DrumBung.lua")
local skid, oil, cost = ADS_FieldServiceSkid, ADS_OilBarrels, ADS_ServiceMaterial
local key = "spec_ADS_TEST.adsFieldServiceSkid"
local ids = world.ids
FillType.DIESEL, FillType.RED_DIESEL = 1001, 1002
world.names[1001], world.names[1002] = "DIESEL", "RED_DIESEL"
local types = {ids.ADS_MOTOR_OIL_ORIGINAL, ids.ADS_UTTO_OIL_ORIGINAL,
    ids.ADS_HYDRAULIC_OIL_ORIGINAL, ids.ADS_COOLANT_ORIGINAL, FillType.DIESEL}
local tools = {"MOTOROIL", "UTTO", "HYDRAULIC", "COOLANT", "DIESEL"}
local player = {rootNode = {x = 0}, farmId = 1, getIsInVehicle = function() return false end,
    targeter = {getLastLookRay = function() return 0, 0, 0, 1, 0, 0 end}}
g_currentMission = {accessHandler = {canPlayerAccess = function() return true end}}
MathUtil.vector3Length = function(x, y, z) return math.sqrt(x*x+y*y+z*z) end
function worldToLocal() return 0, 0, -1 end
oil.showGunFeedback = function() end
local function station(kind, full)
    local daily = kind == "Daily"
    local spec = {isDaily = daily, isBed = kind == "WB", toolHolders = {}, toolOutlets = {},
        stowedHoses = {}, fillers = {}, dailyRearPlane = {}, toolBays = {}}
    if spec.isBed then spec.tanks, spec.slots = {}, {} end
    local units = {}
    if daily then units[1] = {capacity = 90, fillLevel = 42, fillType = 1001, supportedFillTypes = {[1001]=true}} end
    for slot, fillType in ipairs(types) do
        local i = slot + (daily and 1 or 0)
        units[i] = {capacity = 100, fillType = full and fillType or 0, fillLevel = full and 10 or 0,
            supportedFillTypes = {[fillType] = true}}
        if slot == 1 then units[i].supportedFillTypes[ids.ADS_MOTOR_OIL_PREMIUM] = true end
        if slot == 5 then units[i].supportedFillTypes[1002], spec.fuelFillUnitIndex = true, i end
        if spec.isBed then spec.tanks[slot], spec.slots[i] = i, slot end
        spec.fillers[i] = {x = 1}
    end
    local v = world.container(units, true)
    v[key], v.open = spec, true
    function v:adsGetIsDailyServiceBayOpen() return self.open end
    function v:getFillUnitFreeCapacity(i) return units[i].capacity - units[i].fillLevel end
    cost.setCost(v, full and 80 or 0)
    return v
end
local function nozzle(v, slot)
    local holder = {holderType = "ADSSKIDGUN_" .. tools[slot], parent = v}
    v[key].toolHolders[slot] = holder
    return {spec_tethered = {attachedHolder = holder}, [oil.GUN_SPEC] = {dirtyFlag = 1},
        getCarryingPlayer = function() return player end, raiseDirtyFlags = function() end, raiseActive = function() end}
end
local kinds = {"Daily", "WB", "SU"}
for _, a in ipairs(kinds) do
    for _, b in ipairs(kinds) do
        local source, target = station(a, true), station(b, false)
        for slot = 1, 5 do
            local gun = nozzle(source, slot)
            local point = assert(skid.getGunPoint(gun, target))
            local socket = assert(ADS_DrumBung.getSocket(target, point.slot))
            assert(socket.node == skid.getSlotFiller(target, slot) and ADS_DrumBung.getPose(socket, "GUN"))
            assert(point.aimed and point.slot == slot and not skid.getGunPoint(gun, source))
            assert(not oil.startGunPourServer(player, gun, source, nil, slot))
            assert(oil.startGunPourServer(player, gun, target, nil, point.slot))
            local before = cost.getCost(target)
            oil.updateGunPourServer(gun, 1000)
            local moved = target:getFillUnitFillLevel(skid.getSlotTank(target, slot))
            assert(moved > 0)
            world.near(source:getFillUnitFillLevel(skid.getSlotTank(source, slot)) + moved, 10)
            world.near(cost.getCost(target) - before, slot == 5 and 0 or moved * 2)
            world.near(cost.getCost(source) + cost.getCost(target), 80)
            oil.stopGunPourServer(gun)
        end
        if a == "Daily" then world.near(source:getFillUnitFillLevel(1), 42) end
        if b == "Daily" then world.near(target:getFillUnitFillLevel(1), 42) end
    end
end
-- FD-200 -> station takes the unindexed trolley path. Charge follows the
-- actual credit after the station returns any excess to the source.
ADS_MainsCord = {isPowerRequired = function() return true end}
for _, kind in ipairs(kinds) do
    local cart, target = world.trolley("ADS_MOTOR_OIL_ORIGINAL", 30), station(kind, false)
    local battery = cart[oil.DISPENSER_SPEC]
    battery.chargeAh, battery.batteryFlag = 44, cart:getNextDirtyFlag()
    ADS_OilDispenser.setChargeAh(cart, 8.8 + 20 / 288)
    local tool = {spec_tethered = {attachedHolder = {parent = cart}}, [oil.GUN_SPEC] = {dirtyFlag = 1},
        getCarryingPlayer = function() return player end, raiseDirtyFlags = function() end, raiseActive = function() end}
    local tank = skid.getSlotTank(target, 1)
    function target:getFillUnitFillLevelPercentage(i) return self:getFillUnitFillLevel(i) / self:getFillUnitCapacity(i) end
    assert(oil.startGunPourServer(player, tool, target), kind)
    assert(tool[oil.GUN_SPEC].pourSkidTank == tank)
    target.maxCredit = 0.25
    oil.updateGunPourServer(tool, 2000)
    world.near(battery.chargeAh, 8.8 + 0.75 * 20 / 288)
    world.near(target:getFillUnitFillLevel(tank), 0.25)
    target.maxCredit = nil
    oil.updateGunPourServer(tool, 2000)
    world.near(target:getFillUnitFillLevel(tank), 1)
    world.near(cart:getFillUnitFillLevel(1), 29)
    world.near(battery.chargeAh, 8.8)
    assert(battery.restartBlocked and not tool[oil.GUN_SPEC].isPouring)
end
ADS_MainsCord = nil

local source, target = station("SU", true), station("Daily", false)
local gun = nozzle(source, 1)
target:addFillUnitFillLevel(1, 2, 0.1, ids.ADS_MOTOR_OIL_PREMIUM)
assert(not oil.startGunPourServer(player, gun, target, nil, 1))
assert(not oil.startGunPourServer(player, gun, target, nil, 2))
gun = nozzle(source, 5)
source:getFillUnitByIndex(5).fillType = FillType.RED_DIESEL
assert(oil.startGunPourServer(player, gun, target, nil, 5))
oil.updateGunPourServer(gun, 1000)
assert(target:getFillUnitFillType(6) == FillType.RED_DIESEL)
target.open = false
oil.updateGunPourServer(gun, 1000)
assert(not gun[oil.GUN_SPEC].isPouring)
target.open = true
source:getFillUnitByIndex(5).fillType = FillType.DIESEL
assert(not oil.startGunPourServer(player, gun, target, nil, 5))

-- A small remaining space limits the debit. No diesel goes into the
-- Daily's coolant unit (native index 5) or engine (native index 1).
target = station("Daily", false)
target:addFillUnitFillLevel(1, 6, 99.75, FillType.DIESEL)
local before = source:getFillUnitFillLevel(5)
assert(oil.startGunPourServer(player, gun, target, nil, 5))
oil.updateGunPourServer(gun, 1000)
assert(not gun[oil.GUN_SPEC].isPouring)
world.near(source:getFillUnitFillLevel(5), before - 0.25)
world.near(target:getFillUnitFillLevel(6), 100)
world.near(target:getFillUnitFillLevel(5), 0)
world.near(target:getFillUnitFillLevel(1), 42)
target = station("WB", false)
target.maxCredit = 0
assert(oil.startGunPourServer(player, gun, target, nil, 5))
oil.updateGunPourServer(gun, 1000)
world.near(source:getFillUnitFillLevel(5), before - 0.25)
assert(not gun[oil.GUN_SPEC].isPouring)
player.farmId = 2
assert(not oil.startGunPourServer(player, gun, target, nil, 5))

-- The holder and FillUnit APIs stand in for the native vehicle and player.
g_currentModName, g_currentModDirectory = "ADS_TEST", ""
dofile("scripts/ADS_Config.lua")
dofile("scripts/items/ADS_FieldServiceSkid.lua")
dofile("scripts/items/ADS_OilDispenser.lua")

local Skid, Oil = ADS_FieldServiceSkid, ADS_OilBarrels
local specKey = "spec_ADS_TEST.adsFieldServiceSkid"
local fillTypes = {11, 12, 13, 14, 2}
local levels = {10, 20, 30, 40, 7}
FillType = {DIESEL = 2, UNKNOWN = 0}
ToolType = {UNDEFINED = 0}
MathUtil = {vector3Length = function(x, y, z) return math.sqrt(x * x + y * y + z * z) end}
I3DUtil = {indexToObject = function(_, mapping) return mapping end}
local position = {player = {0, 0, 0}, motor = {0, 1, 1}, filler = {0, 1, 2}, other = {1, 1, 1}}
function getWorldTranslation(node) return unpack(position[node]) end
local access, speed, running, held = true, 0, false, nil
g_time = 1
g_server = {}
g_currentMission = {accessHandler = {canPlayerAccess = function() return access end}}
local player = {
    rootNode = "player",
    targeter = {getLastLookRay = function() return 0, 1, 0, 0, 0, 1 end},
    getIsInVehicle = function() return false end,
    getAreHandsHoldingObject = function() return false end,
    getHeldHandTool = function() return held end,
    getCanPickupHandTool = function() return true end,
    setCurrentHandTool = function(_, tool) held = tool end
}
g_localPlayer = player
local station = {
    [specKey] = {}, isServer = true,
    getLastSpeed = function() return speed end,
    getOwnerFarmId = function() return 1 end,
    getFillUnits = function() return levels end,
    getFillUnitExactFillRootNode = function(_, index) return index == 5 and "skidDieselFillRoot" or nil end,
    getFillUnitSupportsFillType = function(_, index, fillType) return fillTypes[index] == fillType end,
    getFillUnitFillType = function(_, index) return fillTypes[index] end,
    getFillUnitFillLevel = function(_, index) return levels[index] end,
    getFillUnitCapacity = function(_, index) return 100 * index end,
    addFillUnitFillLevel = function(_, _, index, delta, fillType)
        assert(fillTypes[index] == fillType)
        levels[index] = levels[index] + delta
        return delta
    end
}
local function holder(kind)
    local dock = {parent = station, holderType = kind, holderNode = kind == "ADSSKIDGUN_MOTOROIL" and "motor" or "other",
        activatable = {takeText = "Take %s", storeText = "Return %s"}}
    local gun = {[Oil.GUN_SPEC] = {}, typeDesc = kind, spec_tethered = {attachedHolder = dock},
        getCarryingPlayer = function(self) return self.carrier end,
        raiseActive = function() end, raiseDirtyFlags = function() end}
    function gun:setHolder(target)
        dock.stored = target == dock and self or nil
        self.carrier = target == player and target or nil
        if target == dock then held = nil end
    end
    dock.stored = gun
    function dock:getHandTool() return self.stored end
    function dock:getSpawnedHandTool() return gun end
    function dock:getCanPickupHandTool(tool) return self.stored == nil and tool == gun end
    return dock, gun
end
local motor, motorGun = holder("ADSSKIDGUN_MOTOROIL")
local utto, uttoGun = holder("ADSSKIDGUN_UTTO")
local hydraulic, hydraulicGun = holder("ADSSKIDGUN_HYDRAULIC")
local coolant, coolantGun = holder("ADSSKIDGUN_COOLANT")
local diesel, dieselGun = holder("ADSSKIDGUN_DIESEL")
local air, airGun = holder("ADSAIRGUN")
local cables, cableTool = holder("ADSCHARGERCABLES")
station.spec_handToolHolders = {handToolHolders = {diesel, air, motor, cables, utto, hydraulic, coolant}}
Skid.onLoad(station)
local loaded = {}
local function finish(_, dock) loaded[#loaded + 1] = dock end
Skid.onHandToolHolderFinished(station, finish, diesel, {key = "vehicle.handToolHolders.handToolHolder(1)"})
assert(#loaded == 0, "an early completion waits for the earlier XML entry")
Skid.onHandToolHolderFinished(station, finish, motor, {key = "vehicle.handToolHolders.handToolHolder(0)"})
assert(loaded[1] == motor and loaded[2] == diesel, "native stream and save use XML order")
Skid.onRegistered(station)

ADS_Canisters = {getFluidInfo = function(fillType) return {consumableKey = fillType, tier = 1} end}
for index, tool in ipairs({motorGun, uttoGun, hydraulicGun, coolantGun, dieselGun}) do
    local fillType, liters, _, source, tank, capacity = Oil.getGunFluid(tool)
    assert(fillType == fillTypes[index] and liters == levels[index] and source == station
        and tank == index and capacity == 100 * index, "each gun uses its own tank, independent of holder load order")
end
local source, outlet, tank = Skid.getToolSupply(airGun)
assert(source == station and outlet == "skidHoseAirGun" and tank == nil)
source, outlet = Skid.getToolSupply(cableTool)
assert(source == station and outlet == "skidCablesStart" and Skid.getChargerMount(station) == cables)
ADS_VehicleToolBox = {MAX_SLOTS = 16}
assert(Skid.getStorageSlotCount() == 12)
assert(Skid.getMaterialLiters(station) == 100, "material allocation excludes diesel")
assert(Skid.getGunPoint(motorGun, false) == nil, "a station gun cannot refill stations")

assert(not motor.activatable:getIsActivatable(), "stations do not use the native R action")
local _, takePoint = Skid.getHolderPoints(player)
assert(takePoint.holder == motor and takePoint.title == "Take " .. motorGun.typeDesc)
Skid.activateHolderPoint(player, takePoint)
assert(held == motorGun and motor:getHandTool() == nil)
assert(Skid.transferHolderTool(station, player, 1, true) == false, "a stale take request cannot return a tool")
assert(Skid.transferHolderTool(station, player, 2, false) == false, "the other holder rejects the gun")
local _, returnPoint = Skid.getHolderPoints(player)
assert(returnPoint.holder == motor and returnPoint.title == "Return " .. motorGun.typeDesc)
Skid.activateHolderPoint(player, returnPoint)
assert(held == nil and motor:getHandTool() == motorGun)
speed = 1
local _, movingPoint = Skid.getHolderPoints(player)
assert(movingPoint == nil and not Skid.transferHolderTool(station, player, 1, true))
speed, access = 0, false
assert(not Skid.transferHolderTool(station, player, 1, true))
access = true
position.player[3] = 20
assert(not Skid.transferHolderTool(station, player, 1, true))
position.player[3] = 0

-- Exercise the registered primary action in both empty and occupied hands.
local function noop() end
Utils = {
    overwrittenFunction = function(original, wrapper)
        return function(self, ...) return wrapper(self, original, ...) end
    end,
    appendedFunction = function(original, after)
        return function(...) original(...); return after(...) end
    end
}
PlayerInputComponent = {update = noop, registerActionEvents = noop, registerGlobalPlayerActionEvents = noop}
InputAction = {ACTIVATE_HANDTOOL = "click"}
HandTool = {
    addActionEvent = function(self, _, target, callback)
        self.click = function(value) callback(target, "click", value) end
    end,
    registerActionEvents = noop
}
ADS_ServicePointHud = {
    getSkidHolderPoints = Skid.getHolderPoints,
    getCaseChoice = noop,
    getFocus = noop
}
dofile("scripts/input/ADS_PlayerInput.lua")
local unrelatedClicks = 0
local function unrelatedAction() unrelatedClicks = unrelatedClicks + 1 end
local hands = {spec_hands = {}, getCarryingPlayer = function() return player end}
HandTool.addActionEvent(hands, "click", hands, unrelatedAction, true, false)
hands.click(1)
assert(held == nil, "a press only arms the holder action")
position.motor[1] = 1
hands.click(0)
assert(held == nil and unrelatedClicks == 0, "release off the marker cancels without picking up an object")
position.motor[1] = 0
g_time = g_time + 1
hands.click(1)
hands.click(0)
assert(held == motorGun and unrelatedClicks == 0, "the primary click selects the holder, not vanilla pickup")
HandTool.addActionEvent(motorGun, "click", motorGun, unrelatedAction, true, true)
g_time = g_time + 1
motorGun.click(1)
motorGun.click(0)
assert(held == nil and motor:getHandTool() == motorGun and unrelatedClicks == 0,
    "clicking a return point consumes the tool's own primary action")

dofile("scripts/items/ADS_HandTools.lua")
local visible = {}
function setVisibility(node, state) visible[node] = state end
cableTool["spec_ADS_TEST.adsHandTools"] = {
    toolKind = "jumperCables", isMobileChargerCables = true, leftPairNode = 1, rightPairNode = 2
}
adsHandTools.onHandToolStored(cables, cableTool)
assert(visible[1] == false and visible[2] == false, "both clamps are hidden on the station")
cables.stored = nil
adsHandTools.onHandToolTaken(cables, cableTool)
assert(visible[1] and visible[2], "both clamps are shown when taken")
cables.stored = cableTool

local fuel = 48
local tractor = {
    getOwnerFarmId = function() return 1 end,
    getConsumerFillUnitIndex = function(_, fillType) return fillType == FillType.DIESEL and 2 or nil end,
    getFillUnitExactFillRootNode = function() return "filler" end,
    getFillUnitCapacity = function() return 50 end,
    getFillUnitFreeCapacity = function() return 50 - fuel end,
    getFillUnitFillLevelPercentage = function() return fuel / 50 end,
    getLastSpeed = function() return 0 end,
    getIsMotorStarted = function() return running end,
    addFillUnitFillLevel = function(_, _, index, delta, fillType)
        assert(index == 2 and fillType == FillType.DIESEL)
        local accepted = math.min(delta, 50 - fuel)
        fuel = fuel + accepted
        return accepted
    end
}
g_currentMission.vehicleSystem = {vehicles = {tractor, station}}
local feedback
Oil.showGunFeedback = function(reason) feedback = reason end
assert(Skid.transferHolderTool(station, player, 5, true))
assert(Skid.getDieselPoint(dieselGun, true).vehicle == tractor)
assert(not Oil.startGunPourServer(player, dieselGun, station), "cannot fuel the supplying station")
running = true
assert(not Oil.startGunPourServer(player, dieselGun, tractor) and feedback == Oil.GUN_FEEDBACK.ENGINE_RUNNING)
running = false
assert(Oil.startGunPourServer(player, dieselGun, tractor))
Oil.updateGunPourServer(dieselGun, 5000)
assert(fuel == 50 and levels[5] == 5 and levels[1] == 10, "transfer stops at the recipient capacity")
assert(not dieselGun[Oil.GUN_SPEC].isPouring and feedback == Oil.GUN_FEEDBACK.REACHED_MAX)
assert(Skid.pourDiesel(station, 5, tractor, 2, 1) == 0 and levels[5] == 5, "rejected fuel goes back to the station")
assert(Skid.transferHolderTool(station, player, 5, false))
assert(Skid.transferHolderTool(station, player, 1, true))
tractor.spec_AdvancedDamageSystem = {}
ADS_Canisters.FEEDBACK = {}
ADS_Canisters.getPourPointBlockReason = function() return nil end
ADS_Canisters.getPourAccessBlockReason = function() return nil end
ADS_Consumables = {getConsumableState = function() return {} end,
    getFluidRoomLiters = function() return 10, 20, 0.5 end}
local used = 0
ADS_Canisters.pourIntoVehicle = function(_, supply, index, fillType, target, amount, materialLiters)
    assert(supply == station and index == 1 and fillType == 11 and target == tractor)
    assert(materialLiters == levels[1] + levels[2] + levels[3] + levels[4])
    used = used + amount
    supply:addFillUnitFillLevel(1, index, -amount, fillType)
end
assert(not Oil.startGunPourServer(player, motorGun, station), "oil cannot be poured back into any station")
assert(Oil.startGunPourServer(player, motorGun, tractor))
Oil.updateGunPourServer(motorGun, 55)
assert(used == 0, "the station waits for the timed pour step")
Oil.updateGunPourServer(motorGun, 65)
assert(used > 0 and levels[1] == 10 - used and levels[5] == 5)
assert(motorGun[Oil.GUN_SPEC].pourStepMs == 20, "the time remainder is retained")
-- Old slot IDs remain readable. Overflow objects must come back into the world.
dofile("scripts/items/ADS_VehicleToolBox.lua")
local items = {
    {uniqueId = "kept", stored = true},
    {uniqueId = "overflow", stored = true}
}
g_currentMission.vehicleSystem.vehicles = items
ADS_Canisters.CANISTER_CAPACITY_LITERS = 5
ADS_Canisters.getCanisterFluid = function() return 11, 5, 5 end
ADS_Canisters.isStored = function(item) return item.stored end
ADS_Canisters.unparkStoredServer = function(item)
    item.stored = false
    return true
end
ADS_Utils = {getDropPositionBesideVehicle = function() return 0, 0, 0 end}
function getWorldRotation() return 0, 0, 0 end
NetworkUtil = {getObjectId = function(item) return item == items[1] and 1 or 2 end}
local savedSlots = {["skid.toolBox.item(0)#slot"] = 12, ["skid.toolBox.item(0)#uniqueId"] = "kept",
    ["skid.toolBox.item(1)#slot"] = 13, ["skid.toolBox.item(1)#uniqueId"] = "overflow"}
local xml = {
    hasProperty = function(_, key) return savedSlots[key .. "#slot"] ~= nil end,
    getValue = function(_, key) return savedSlots[key] end
}
ADS_VehicleToolBox.loadState(station, xml, "skid")
ADS_VehicleToolBox.update(16)
local count, ids = ADS_VehicleToolBox.getNetworkState(station)
assert(count == 12 and ids[12] == 1 and items[1].stored and not items[2].stored)
print("Field service station holder, fuel and locker checks passed")

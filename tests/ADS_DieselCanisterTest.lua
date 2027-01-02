-- FC20 reuses the native canister transfer path for diesel and service fluids.
local world = dofile("tests/ADS_DrumFixture.lua")
local C, S = ADS_Canisters, ADS_ServiceMaterial
local ids, names = world.ids, world.names
local DIESEL, OIL = #names + 1, ids.ADS_MOTOR_OIL_ORIGINAL
names[DIESEL], ids.DIESEL, FillType.DIESEL = "DIESEL", DIESEL, DIESEL
local filename = "/mod/objects/dieselCan20/dieselCan20.xml"
local materialSpec = "spec_ADS_TEST.adsServiceMaterial"

local function newFC20(savegame)
    local can = world.canister(20, nil, nil, "DIESEL")
    can.configFileName = filename
    -- DIESEL support is present in the new item's native XML before onLoad.
    can:getFillUnitByIndex(1).supportedFillTypes[DIESEL] = true
    S.onLoad(can, savegame)
    return can
end

local can = newFC20()
local unit = can:getFillUnitByIndex(1)
world.near(can:addFillUnitFillLevel(1, 1, 20, DIESEL), 20)
S.setCost(can, 60)
assert(C.isGrippable(can))
assert(C.getHandToolFilenameFor(can) == "/mod/objects/dieselCan20/dieselCan20Hand.xml")
assert(C.getShopPrice({xmlFilename = filename, price = 60}, {}) == nil, "uses the XML shop price")
local fillType, liters, capacity, info = C.getCanisterFluid(can)
assert(fillType == DIESEL and liters == 20 and capacity == 20 and info.isFuel and info.consumableKey == "diesel")
assert(C.getFluidInfo(DIESEL) == nil, "native diesel is not a workshop consumable")
assert(C.getCanisterRoom(can, OIL) == 0)
assert(C.getCanisterRoom(world.canister(10), DIESEL) == 0, "existing canisters do not accept diesel")

I3DUtil = {indexToObject = function(_, key, mappings) return mappings[key] end}
ADS_VehicleToolBox.getStoredContainer = function() end
function localDirectionToWorld() return 0, 1, 0 end
local neck = {x = 0}
can.i3dMappings = {pourSpout = neck}
assert(C.getPourNeck(can).node == neck, "standing FC20 uses its authored spout")

local target = world.canister(20)
target[materialSpec] = nil
target:getFillUnitByIndex(1).supportedFillTypes = {[DIESEL] = true}
local filler, openCount = {x = 2}, 0
ADS_DieselGenerator = {
    getFuelFiller = function(vehicle) if vehicle == target then return filler end end,
    canReachFuelFiller = function(vehicle, player)
        return vehicle == target and player.reachable and player.farmId == 1 and not target.running
    end,
    getFuelRoom = function(vehicle, typeIndex)
        if typeIndex ~= DIESEL then return 0, true end
        return vehicle:getFillUnitCapacity(1) - vehicle:getFillUnitFillLevel(1), false
    end,
    setFuelCapOpenServer = function(vehicle, isOpen)
        assert(vehicle == target)
        openCount = openCount + (isOpen and 1 or -1)
    end
}
local player = {farmId = 1, reachable = true}
local held = {vehicle = can, canPour = true, dirtyFlag = 1}
local tool = {
    [C.HAND_TOOL_SPEC_NAME] = held,
    getCarryingPlayer = function() return player end,
    raiseDirtyFlags = function() end,
    raiseActive = function() end
}
assert(ADS_Config.HAND_TOOLS.CANISTER_POUR_LITERS_PER_SECOND.diesel == 2)
assert(C.getHeldContentKey(tool) == "diesel" and C.getHeldPourKey(tool) == nil)
assert(C.getPourSocket(target, 1).node == filler and C.getPourSocket(target, 2) == nil)
assert(not C.startPourServer({}, tool, target, nil, 1))
assert(not C.startPourServer(player, tool, target, nil, 2))
target.running = true
assert(not C.startPourServer(player, tool, target, nil, 1) and openCount == 0)
target.running = false
assert(C.startPourServer(player, tool, target, nil, 1) and openCount == 1)
C.updatePourServer(tool, 1000)
world.near(held.fillLevel, 18)
world.near(held.pourLevel, 0.1)
world.near(S.getCost(can), 54)
player.reachable = false
C.updatePourServer(tool, 1000)
assert(not held.isPouring and openCount == 0)
world.near(target:getFillUnitFillLevel(1), 2)

player.reachable, can.refuseDebit = true, true
assert(C.startPourServer(player, tool, target, nil, 1))
C.updatePourServer(tool, 1000)
world.near(target:getFillUnitFillLevel(1), 2, "fuel rolled back after rejected debit")
assert(not held.isPouring and openCount == 0)
can.refuseDebit = false
assert(C.startPourServer(player, tool, target, nil, 1))
C.updatePourServer(tool, 15000)
assert(not held.isPouring and openCount == 0 and C.isGrippable(can))
world.near(target:getFillUnitFillLevel(1), 20)
world.near(can:getFillUnitFillLevel(1), 0)
world.near(S.getCost(can), 0)
S.onFillUnitFillLevelChanged(can, 1)
assert(can[materialSpec].hasCanisterTape and C.getFactoryFillType(can) == DIESEL)

-- A service station can replenish a standing FC20 without charging its
-- oil/coolant balance. Only the canister may operate the generator cap.
do
    dofile("scripts/ADS_Utils.lua")
    Utils = {
        appendedFunction = function(original, after)
            return function(...) original(...); return after(...) end
        end,
        overwrittenFunction = function(original, wrapper)
            return function(self, ...) return wrapper(self, original, ...) end
        end
    }
    LoadTrigger = {loadTriggerCallback = function() end, toggleLoading = function() return "native" end}
    dofile("scripts/items/ADS_FieldServiceSkid.lua")
    local skid, oil = ADS_FieldServiceSkid, ADS_OilBarrels
    local station = world.canister(100)
    station:getFillUnitByIndex(1).supportedFillTypes[DIESEL] = true
    station:addFillUnitFillLevel(1, 1, 6, DIESEL)
    S.setCost(station, 37)
    local gun = {[oil.GUN_SPEC] = {dirtyFlag = 1}, getCarryingPlayer = function() return player end,
        raiseActive = function() end, raiseDirtyFlags = function() end}
    player.rootNode = {x = 0}
    function player:getIsInVehicle() return false end
    skid.getToolSupply = function() return station, nil, 1, true end
    skid.isFluidStation = function(v) return v == station end
    skid.canUseToolSupply = function() return true end
    assert(not oil.startGunPourServer(player, gun, target, nil, 1))
    assert(oil.startGunPourServer(player, gun, can, nil, 1))
    oil.updateGunPourServer(gun, 1000)
    world.near(can:getFillUnitFillLevel(1), 4)
    world.near(station:getFillUnitFillLevel(1), 2)
    world.near(S.getCost(station), 37)
    oil.stopGunPourServer(gun)
    -- Pour back through the SU-400's separate exterior filler. Slot five
    -- resolves to the configured native tank, independently of the shutters.
    station.typeName = "ADS_TEST.adsSuperDutyWorkshop"
    station["spec_ADS_TEST.adsFieldServiceSkid"] = {
        isBed = true, tanks = {[5] = 1}, slots = {[1] = 5}, fillers = {[1] = filler}, toolBays = {}
    }
    function station:getFillUnitFreeCapacity(i) return self:getFillUnitCapacity(i) - self:getFillUnitFillLevel(i) end
    function station:adsGetIsDailyServiceBayOpen() return false end
    MathUtil.vector3Length = function(x, y, z) return math.sqrt(x*x + y*y + z*z) end
    g_currentMission = {accessHandler = {canPlayerAccess = function() return true end}}
    S.setCost(can, 12)
    assert(skid.getGunPoint(tool, station).slot == 5 and C.getPourSocket(station, 5).node == filler)
    assert(C.startPourServer(player, tool, station, nil, 5))
    C.updatePourServer(tool, 1000)
    world.near(can:getFillUnitFillLevel(1), 2)
    world.near(station:getFillUnitFillLevel(1), 4)
    world.near(S.getCost(station), 37)
    world.near(S.getCost(can), 6)
    station.getLastSpeed = function() return 20 end
    C.updatePourServer(tool, 1000)
    assert(not held.isPouring)
    world.near(station:getFillUnitFillLevel(1), 4)
    station.getLastSpeed = function() return 0 end
    assert(C.startPourServer(player, tool, station, nil, 5))
    C.updatePourServer(tool, 1000)
    world.near(S.getCost(can), 0)
    world.near(S.getCost(station), 37)
    world.near(station:getFillUnitFillLevel(1), 6)
end

-- Fuel pumps use the native LoadTrigger, even though a loose FC20 has no driver.
do
    local function native() return false end
    local function allowed() return S.getAllowLoadTriggerActivation(can, native, can) end
    local upright, driven, shown = true, nil, nil
    local direction = localDirectionToWorld
    function localDirectionToWorld() return 0, upright and 1 or 0, 0 end
    g_localPlayer = player
    function player:getCurrentVehicle() return driven end
    function player:getIsInVehicle() return driven ~= nil end
    function can:getFillUnitAllowsFillType(index, kind)
        return self:getFillUnitSupportsFillType(index, kind)
            and (self:getFillUnitFillLevel(index) == 0 or self:getFillUnitFillType(index) == kind)
    end
    assert(allowed(), "the owner beside an empty upright can may refill it")
    world.near(C.fillCanister(can, DIESEL, 4, 0), 4)
    assert(allowed(), "partial diesel top-up")
    driven = {}
    assert(not allowed(), "a driver at the same pump must not select the can")
    driven, player.farmId = nil, 2
    assert(not allowed(), "foreign can")
    player.farmId, player.rootNode.x = 1, 5
    assert(not allowed(), "too far from the can")
    player.rootNode.x, upright = 0, false
    assert(not allowed(), "lying down")
    upright, player.hands = true, {spec_hands = {heldItemNode = can.rootNode}}
    g_currentMission.playerSystem = {getPlayerCount = function() return 1 end, getPlayerByIndex = function() return player end}
    assert(not allowed(), "a carried can is unavailable")
    player.hands, g_currentMission.playerSystem = nil, nil
    g_isDedicatedServer = true
    assert(not allowed())
    g_isDedicatedServer = nil
    assert(S.getAllowLoadTriggerActivation(world.canister(10), function() return "native" end) == "native")
    g_currentMission.getFarmId = function() return 1 end
    SiloDialog = {show = function(_, _, _, levels) shown = levels end}
    local pump = {autoStart = true, validFillableObject = can, validFillableFillUnitIndex = 1,
        source = {getName = function() return "Pump" end,
            getAllFillLevels = function() return {[DIESEL] = 100, [OIL] = 100} end}}
    assert(LoadTrigger.toggleLoading(pump) == "native", "base-game pumps retain their filling and payment flow")
    pump.autoStart = false
    can:addFillUnitFillLevel(1, 1, -4, DIESEL)
    LoadTrigger.toggleLoading(pump)
    assert(shown[DIESEL] == 100 and shown[OIL] == nil, "only diesel in the on-foot station dialog")
    world.near(C.fillCanister(can, OIL, 1, 0), 1)
    assert(not allowed(), "no diesel in engine oil")
    can:addFillUnitFillLevel(1, 1, -1, OIL)
    localDirectionToWorld, g_localPlayer = direction, nil
end

-- No drum index for an engine. Resolve the real consumer independently of
-- the ADS consumables, which can be absent on the recipient.
do
    dofile("scripts/core/ADS_ServicePoints.lua")
    local fuel, running, access, aimed, speed = 197, false, true, true, 0
    local tractor = {
        rootNode = {x = 0},
        getFullName = function() return "Tractor" end,
        getConsumerFillUnitIndex = function(_, kind) return kind == DIESEL and 2 or nil end,
        getFillUnitExactFillRootNode = function() return filler end,
        getFillUnitAllowsFillType = function(_, i, kind) return i == 2 and kind == DIESEL end,
        getFillUnitFreeCapacity = function() return 200 - fuel end,
        getFillUnitCapacity = function() return 200 end,
        getFillUnitFillLevelPercentage = function() return fuel / 200 end,
        getLastSpeed = function() return speed end,
        getIsMotorStarted = function() return running end,
        getOwnerFarmId = function() return 1 end,
        addFillUnitFillLevel = function(_, farm, index, delta, kind)
            assert(index == 2 and kind == DIESEL and farm == 1 and fuel + delta <= 200)
            fuel = fuel + delta
            return delta
        end
    }
    g_currentMission.accessHandler.canPlayerAccess = function() return access end
    g_currentMission.showBlinkingWarning = function() end
    g_localPlayer = player
    player.getHeldHandTool = function() return tool end
    player.rootNode.x = 1
    ADS_ServicePointHud = {getPourTarget = function() if aimed then return tractor end end}
    world.near(C.fillCanister(can, DIESEL, 10, 30), 10)
    held.capacity, held.fillTypeIndex, held.fillLevel = 20, DIESEL, 10
    local hint, _, _, actionKey, title, target = C.getPourHint(tool)
    assert(hint == "ads_skid_gun_refuel" and actionKey == "ads_skid_gun_refuel")
    assert(title == hint and target == "Tractor")
    running = true
    assert(not C.startPourServer(player, tool, tractor))
    running, access = false, false
    assert(not C.startPourServer(player, tool, tractor))
    access, speed = true, 20
    assert(not C.startPourServer(player, tool, tractor))
    speed = 0
    C.requestPourStart(tool)
    assert(held.isPouring and held.pourDieselTank == 2)
    C.updatePourClient(tool)
    C.updatePourServer(tool, 1000)
    local display = C.getLocalPourDisplay()
    assert(display.targetIsTank and display.consumableKey == "diesel" and display.capacity == 200)
    world.near(display.liters, 199)
    world.near(display.sourceLiters, 8)
    held.pourConsumableKey = nil
    assert(C.getLocalPourDisplay().consumableKey == "diesel", "remote HUD without server-only state")
    held.pourConsumableKey = "diesel"
    world.near(S.getCost(can), 24)
    aimed = false
    C.updatePourClient(tool)
    assert(not held.isPouring and not held.pourRequested and held.pourDieselTank == nil)
    assert(C.startPourServer(player, tool, tractor))
    player.rootNode.x = 10
    C.updatePourServer(tool, 1000)
    assert(not held.isPouring and fuel == 199, "server stops an out-of-reach pour")
    player.rootNode.x = 1
    assert(C.startPourServer(player, tool, tractor))
    running = true
    C.updatePourServer(tool, 1000)
    assert(not held.isPouring and fuel == 199, "engine started during a pour")
    running = false
    assert(C.startPourServer(player, tool, tractor))
    C.updatePourServer(tool, 5000)
    assert(not held.isPouring and fuel == 200 and can:getFillUnitFillLevel(1) == 7, "no overflow")
    assert(not C.startPourServer(player, tool, tractor), "full tank")
    fuel = 150
    assert(C.startPourServer(player, tool, tractor))
    C.updatePourServer(tool, 5000)
    assert(not held.isPouring and fuel == 157 and can:getFillUnitFillLevel(1) == 0)
    world.near(S.getCost(can), 0)
    g_localPlayer, ADS_ServicePointHud = nil, nil
end

for index, name in ipairs(names) do
    assert(unit.supportedFillTypes[index], "supports " .. name)
    world.near(C.fillCanister(can, index, 5, 0), 5)
    assert(C.getCanisterFluid(can) == index)
    assert(C.getCanisterRoom(can, index) == 15)
    world.near(can:addFillUnitFillLevel(1, 1, -5, index), -5)
end
world.near(C.fillCanister(can, OIL, 7, 12), 7)
target:addFillUnitFillLevel(1, 1, -1, DIESEL)
assert(not C.startPourServer(player, tool, target, nil, 1) and openCount == 0, "engine oil cannot refuel the generator")

local saveKey, xml = "vehicles.vehicle(0)", world.xml()
S.saveToXMLFile(can, xml, saveKey .. ".ADS_TEST.adsServiceMaterial")
local reloaded = newFC20({key = saveKey, xmlFile = xml})
-- FillUnit restores contents after service-material setup.
reloaded:addFillUnitFillLevel(1, 1, 7, OIL)
assert(reloaded[materialSpec].hasCanisterTape and C.getFactoryFillType(reloaded) == DIESEL)
assert(C.getCanisterFluid(reloaded) == OIL and S.getCost(reloaded) == 12)

-- The steel proxy is pourable without any plastic body variants, and the
-- standing can's clip controls the cap after the factory fluid is replaced.
local cap, time = {}, nil
can.i3dMappings.canisterVisual, can.i3dMappings.capHinge = {}, cap
can.components = {}
function getAnimCharacterSet(node) assert(node == cap); return 1 end
function getAnimClipIndex(character, name) assert(character == 1 and name == "open"); return 0 end
function getAnimClipDuration() return 1000 end
function assignAnimTrackClip() end
function setAnimTrackLoopState() end
function enableAnimTrack() end
function disableAnimTrack() end
function setAnimTrackTime(_, _, value, immediate) assert(immediate); time = value end
dofile("scripts/items/ADS_CanisterHandTool.lua")
local itemBody, heldBody = {material = 3, red = 0.1}, {material = 4}
can.i3dMappings.bodyDiesel = itemBody
ADS_Utils = {isHeadlessServer = function() return false end}
ClassIds = {SHAPE = 1}
function getHasClassId() return true end
function getMaterial(node, index) assert(index == 0); return node.material end
function setMaterial(node, material, index) assert(index == 0); node.material = material end
function getHasShaderParameter() return true end
function getShaderParameter(node) return node.red, 0.2, 0.3, 1 end
function setShaderParameter(node, _, red) node.red = red end
local grip = {isClient = true, components = {}, i3dMappings = {bodyDiesel = heldBody},
    getNextDirtyFlag = function() return 1 end}
adsCanisterHandTool.onLoad(grip)
assert(grip[C.HAND_TOOL_SPEC_NAME].canPour)
adsCanisterHandTool.setCanisterVehicle(grip, can)
assert(heldBody.material == itemBody.material and heldBody.red == itemBody.red, "shop paint remains on held steel")
local effect = adsCanisterHandTool.takeItemCap(can)
assert(effect ~= nil and time == 1000)
adsCanisterHandTool.putItemCap(effect)
assert(time == 0)

-- Storage follows the FC20 body, including after a change of contents.
dofile("scripts/items/ADS_VehicleToolBox.lua")
local storage = ADS_VehicleToolBox
local dieselCan = newFC20()
assert(storage.getItemKind(dieselCan) == storage.KIND.CANISTER, "empty FC20 fits")
world.near(dieselCan:addFillUnitFillLevel(1, 1, 20, DIESEL), 20)
assert(storage.getItemKind(dieselCan) == storage.KIND.CANISTER, "full FC20 fits")
assert(storage.getItemKind(reloaded) == storage.KIND.CANISTER, "FC20 refilled with oil still fits")
assert(storage.getItemKind(world.canister(20)) == nil, "other 20 L containers stay excluded")
assert(storage.getItemKind(world.canister(30)) == nil, "30 L cans still require a large locker")

print("ADS_DieselCanisterTest: PASS")

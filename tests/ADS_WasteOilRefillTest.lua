local world = dofile("tests/ADS_DrumFixture.lua")
Class = function(class) return {__index = class} end
Event = {new = function(mt) return setmetatable({}, mt) end}
InitEventClass = function() end
dofile("scripts/events/ADS_CanisterEvent.lua")
dofile("scripts/items/ADS_DrumBung.lua")
dofile("scripts/items/ADS_UsedFluids.lua")
dofile("scripts/items/ADS_PowerOutlet.lua")
dofile("scripts/items/ADS_OilDrainCart.lua")
dofile("scripts/items/ADS_WasteOilRefill.lua")
dofile("scripts/items/ADS_WasteOilGenerator.lua")

local refill, pump, used, canisters = ADS_WasteOilRefill, ADS_OilDrainCart, ADS_UsedFluids, ADS_Canisters
local oil, mixed = world.ids.ADS_USED_OIL, world.ids.ADS_USED_COOLANT
local step = ADS_Config.OIL_DRAIN_CART.PUMP_STEP_MS
local movedPerStep = ADS_Config.OIL_DRAIN_CART.PUMP_LITERS_PER_SECOND * step * 0.001
local capacity = ADS_Config.WASTE_OIL_GENERATOR.CAPACITY_L
local loadHistory = {}
ADS_Electricity = {
    setLoad = function(_, kW) loadHistory[#loadHistory + 1] = kW end,
    toolChanged = function() end,
    flushAll = function() end
}
ADS_Utils = {isHeadlessServer = function() return false end}
ADS_WallMount = {canSeeControl = function(target) return not target.obstructed end}
ADS_PushCart = {getGunCarrier = function(tool) return tool.cart end}
ADS_MainsCord = {getIsPowered = function(cart) return not cart.unpowered end, getHeld = function() end}
FarmManager = {SPECTATOR_FARM_ID = 0}
g_time = 0

function getWorldTranslation(node) return node.x or 0, node.y or 0, node.z or 0 end
function worldToLocal(node, x, y, z) return x - (node.x or 0), y - (node.y or 0), z - (node.z or 0) end
function entityExists(node) return node ~= nil end
function getParent() return 0 end
function getHasShaderParameter() return false end
CollisionFlag = {STATIC_OBJECT = 1, BUILDING = 2, TREE = 4, VEHICLE = 8, VEHICLE_FORK = 16,
    DYNAMIC_OBJECT = 32, TERRAIN = 64, ROAD = 128}
local rayActor, rayShape
function raycastAll(_, _, _, _, _, _, _, callback, target)
    if rayActor ~= nil then
        local x, y, z = getWorldTranslation(rayShape)
        target[callback](target, rayActor, x, y, z, 1, 0, 0, 0, 0, rayShape)
    end
end

local objects = {}
g_currentMission = {
    accessHandler = {canPlayerAccess = function(_, object, player) return not object.denied and player.farmId == 1 end},
    getNodeObject = function(_, node) return objects[node] end,
    showBlinkingWarning = function(self, text) self.warning = text end
}
local player = {
    farmId = 1, rootNode = {z = 1}, getHeldHandTool = function(self) return self.held end,
    getIsInVehicle = function(self) return self.inVehicle end, getCanPickupHandTool = function() return true end,
    getAreHandsHoldingObject = function() return false end,
    setCurrentHandTool = function(self, tool) self.held = tool end,
    targeter = {getLastLookRay = function() return 0, 0.5, 1, 0, 0, -1 end}
}
g_localPlayer = player

local function gun()
    return {isServer = true, [ADS_OilBarrels.GUN_SPEC] = {dirtyFlag = 1},
        getCarryingPlayer = function(self) return self.carrier end, raiseDirtyFlags = function() end,
        raiseActive = function() end,
        setHolder = function(self, owner)
            local dock = self.spec_tethered.attachedHolder
            if owner == dock then
                if self.carrier ~= nil then self.carrier.held = nil end
                self.carrier, dock.tool = nil, self
            else
                self.carrier, dock.tool = owner, nil
            end
        end}
end

local function generator()
    local wand = gun()
    local state = {liters = 0, outputKW = 0, hatchOpen = true, flag = 1,
        fillingNode = {y = 0.5, z = 0.5}, wandNode = {y = 0.5, z = 0.5}, hoseNode = {y = 0.8, z = 0.5}}
    local item = {rootNode = {}, isServer = true, isClient = true, adsWasteOilGenerator = state,
        getOwnerFarmId = function() return 1 end, getName = function() return "WO-8" end,
        getIsSynchronized = function() return true end, raiseDirtyFlags = function() end}
    local dock = {holderType = refill.HOLDER_TYPE, parent = item, holderNode = state.wandNode, tool = wand,
        getSpawnedHandTool = function() return wand end, getHandTool = function(self) return self.tool end,
        getCanPickupHandTool = function() return true end}
    wand.spec_tethered = {attachedHolder = dock, maximumRange = 12}
    wand[ADS_OilBarrels.GUN_SPEC].isWastePickup = true
    item.spec_handToolHolders = {handToolHolders = {dock}}
    ADS_WasteOilGenerator.instances[item] = state
    return item, state, wand
end

local function stepPump(tool, steps)
    for _ = 1, steps or 1 do
        g_time = g_time + step
        pump.updatePumpServer(tool, step)
    end
end

local function rawVessel(liters, fillType)
    local source = world.container({{fillLevel = liters, fillType = fillType, capacity = 200,
        supportedFillTypes = {[oil] = true, [mixed] = true}}}, true)
    source.isAddedToPhysics = true
    return source
end

local item, state, wand = generator()
local generatorControl = ADS_WasteOilGenerator.getControlKey
local controlPreview = ADS_WasteOilGenerator.getControlPreviewNode
assert(refill.findFillerTarget(player) == item and refill.getWandAction(item, player) == wand)
assert(generatorControl(item, player, "wand") == "ads_wo8_take")
assert(controlPreview(item, player, "wand") == nil)
player.rootNode.z = -0.5
assert(controlPreview(item, player, "wand") == state.wandNode)
assert(generatorControl(item, player, "wand") == nil and not refill.requestWandServer(item, player, false))
item.denied = true
assert(controlPreview(item, player, "wand") == nil)
item.denied = nil
state.hatchOpen = false
assert(controlPreview(item, player, "wand") == nil)
state.switchNode, state.hatchNode = {z = 0.25}, {z = 0.25}
assert(controlPreview(item, player, "hatch") == state.hatchNode and not generatorControl(item, player, "hatch"))
assert(controlPreview(item, player, "switch") == state.switchNode and not generatorControl(item, player, "switch"))
player.rootNode.z = 1
assert(controlPreview(item, player, "hatch") == nil and generatorControl(item, player, "hatch") == "ads_wo8_open")
state.hatchOpen = false
assert(refill.findFillerTarget(player) == nil and not refill.requestWandServer(item, player, false))
state.hatchOpen = true
item.obstructed = true
assert(not refill.requestWandServer(item, player, false))
item.obstructed = false
player.farmId = 2
assert(generatorControl(item, player, "wand") == nil)
assert(not refill.requestWandServer(item, player, false))
player.farmId = 1
assert(refill.requestWandServer(item, player, false) and player.held == wand and refill.isBusy(item))
refill.updatePresentation(item)
assert(not getVisibility(state.wandNode))

local pallet = world.pallet({painted = true, places = 2})
pallet.isAddedToPhysics = true
pallet.rootNode.z = 2
function pallet:getFillUnits() return self.spec_fillUnit.fillUnits end
pallet:addFillUnitFillLevel(1, 1, 5, mixed)
pallet:addFillUnitFillLevel(1, 2, 10, oil)
local drum1, drum2 = ADS_BarrelPallet.getWasteDrumCollider(pallet, 1), ADS_BarrelPallet.getWasteDrumCollider(pallet, 2)
drum1.z, drum2.z, drum2.x = 2, 2, 0.6
objects[pallet.rootNode], rayActor, rayShape = pallet, pallet.rootNode, drum2
local targeted, index = pump.findWasteDrumTarget(player, true, true)
assert(targeted == pallet and index == 2, "selection uses the individual drum collider")
assert(not pump.startPumpServer(wand, player, pallet, 1), "mixed waste cannot start the pump")
assert(not pump.startPumpServer(wand, player, pallet, 3), "an absent drum is not a source")
assert(pump.startPumpServer(wand, player, pallet, index))
assert(state.pumping and state.refillActive and not state.running and #loadHistory == 1 and loadHistory[1] > 0)
assert(used.isSourceReserved(pallet, 2) and not used.isSourceReserved(pallet, 1))
assert(not used.settleInventoryWasteServer(pallet, {pallets = {pallet}, parts = {}, lines = {}, total = 0}))
stepPump(wand, 2)
world.near(state.liters, movedPerStep * 2)
world.near(pallet:getFillUnitFillLevel(1), 5)
world.near(pallet:getFillUnitFillLevel(2) + state.liters, 10)

-- Access loss releases both reservations and stops billing, before another tick moves oil.
pallet.denied = true
stepPump(wand)
assert(not state.pumping and not state.refillActive and loadHistory[2] == 0 and not refill.isTransferBusy(item))
assert(not used.isSourceReserved(pallet, 2))
world.near(state.liters, movedPerStep * 2)
pallet.denied = false
player.farmId = 2
assert(not pump.startPumpServer(wand, player, pallet, 2), "a farm change still prohibits pumping")
local returnKey, returnNode, returning, _, returnTool = generatorControl(item, player, "wand")
assert(returnKey == "ads_wo8_return" and returnNode == state.wandNode and returning and returnTool == wand)
local other = generator()
assert(not refill.requestWandServer(other, player, true), "another station cannot take the wand")
ADS_WasteOilGenerator.instances[other] = nil
assert(not refill.requestWandServer(item, player, false), "a pickup request cannot return the wand")
player.rootNode.z = 4
assert(generatorControl(item, player, "wand") == nil and not refill.requestWandServer(item, player, true))
player.rootNode.z = 1
item.obstructed = true
assert(not refill.requestWandServer(item, player, true))
item.obstructed = false
assert(refill.requestWandServer(item, player, true) and not refill.isBusy(item))
assert(not refill.requestWandServer(item, player, false), "the wand cannot be taken back after access is lost")
player.farmId = 1
assert(refill.requestWandServer(item, player, false))
item.denied = true
assert(generatorControl(item, player, "wand") == "ads_wo8_return" and refill.requestWandServer(item, player, true))
assert(not refill.requestWandServer(item, player, false))
item.denied = false
refill.updatePresentation(item)
assert(getVisibility(state.wandNode))

-- Automatically spawned waste pallets share one unit across visible drums.
-- The second drum can be aimed while present but is no longer a valid source
-- when the level drops below the threshold that hides it.
local automatic = rawVessel(200.1, oil)
automatic:getFillUnitByIndex(1).capacity = 400
automatic:getFillUnitByIndex(1).fillLevel = 200.1
automatic[ADS_OilBarrels.PALLET_SPEC] = {litersPerBarrel = 200, barrels = {{collision = drum1}, {collision = drum2}}}
objects[automatic.rootNode], rayActor = automatic, automatic.rootNode
assert(refill.requestWandServer(item, player, false))
targeted, index = pump.findWasteDrumTarget(player, true, true)
assert(targeted == automatic and index == 2)
assert(pump.startPumpServer(wand, player, automatic, 2))
stepPump(wand, 2)
world.near(automatic:getFillUnitFillLevel(1), 200.1 - movedPerStep)
assert(not state.pumping and not used.isSourceReserved(automatic))
assert(not pump.startPumpServer(wand, player, automatic, 2))
assert(refill.requestWandServer(item, player, true))

-- The OD-65 supplies the external port under its own power. A successful
-- transaction credits only remaining tank space, with no WO-8 pump charge.
local cart = rawVessel(4, oil)
cart["spec_ADS_TEST.adsOilDrainCart"] = {}
local cartGun = gun()
cartGun.cart, cartGun.carrier = cart, player
cartGun.spec_tethered = {attachedHolder = {holderNode = {z = 1}}, maximumRange = 12}
player.held = cartGun
state.liters = capacity - 0.1
cart.unpowered = true
assert(not pump.startPumpServer(cartGun, player, item, 1))
cart.unpowered = false
assert(pump.startPumpServer(cartGun, player, item, 1))
stepPump(cartGun)
assert(not cartGun[ADS_OilBarrels.GUN_SPEC].isPouring and not refill.isBusy(item) and #loadHistory == 4)
world.near(state.liters, capacity)
world.near(cart:getFillUnitFillLevel(1), 3.9)

-- Waste pickup hoses use the bound source tank, including an alternate layout
-- whose waste unit is 7. A closed locker or a mixed tank cannot deliver oil.
local station = world.container({{}, {}, {}, {}, {}, {}, {fillLevel = 3, fillType = oil, capacity = 80,
    supportedFillTypes = {[oil] = true, [mixed] = true}}}, true)
local hose = gun()
hose.carrier, player.held = player, hose
hose.spec_tethered = {attachedHolder = {holderNode = {z = 1}}, maximumRange = 12}
hose[ADS_OilBarrels.GUN_SPEC].isWastePickup = true
ADS_FieldServiceSkid = {
    getWasteToolSupply = function(tool) if tool == hose then return station, nil, 7 end end,
    canUseToolSupply = function() return station.lockerOpen == true end
}
state.liters = 0
assert(not pump.startPumpServer(hose, player, item, 1))
station.lockerOpen = true
assert(pump.startPumpServer(hose, player, item, 1))
stepPump(hose)
world.near(state.liters, movedPerStep)
world.near(station:getFillUnitFillLevel(7), 3 - movedPerStep)
assert(used.isSourceReserved(station, 7) and #loadHistory == 4)
refill.release(item)
assert(not used.isSourceReserved(station, 7) and not refill.isBusy(item))

-- A genuine canister proxy supplies the same tank by gravity. Test an
-- authoritative rejection after withdrawal, then a completed fill step.
local canister = world.canister(20, "ADS_USED_OIL", 8, "ADS_MOTOR_OIL_ORIGINAL")
local handSpec = {vehicle = canister, canPour = true, dirtyFlag = 1}
local handTool = {[canisters.HAND_TOOL_SPEC_NAME] = handSpec, getCarryingPlayer = function() return player end,
    raiseDirtyFlags = function() end, raiseActive = function() end}
canisters.isParked = function(source) return source == canister end
player.held = handTool
assert(canisters.findPourTarget(handTool) == item)
assert(canisters.getDrumPourBlockKey(mixed, item, 1, player) == "ads_wo8_refill_oil_only")

-- A remote client knows the station is busy even before it receives any tool
-- activity. An acknowledged pour at this exact filler belongs to this tool.
item.isServer, state.refillActive, state.pumping = false, true, true
local busyText = "ads_wo8_refill_busy"
assert(select(3, canisters.getPourHint(handTool)) == busyText)
canisters.requestPourStart(handTool)
assert(g_currentMission.warning == busyText and not handSpec.pourRequested)
state.pumping = false
handSpec.pourRequested, handSpec.pourRequestVehicle, handSpec.pourRequestDrumIndex = true, item, 1
assert(canisters.getDrumPourBlockKey(oil, item, 1, player) == busyText, "a pending request does not reserve the station")
local targetStream = {}
NetworkUtil.getObjectId = function(object) return object == item and 11 or 12 end
NetworkUtil.getObject = function(id) return id == 11 and item or other end
ADS_DrumBung.writeTarget(targetStream, {pourVehicle = item, pourDrumIndex = 1})
ADS_DrumBung.readTarget(targetStream, handSpec)
handSpec.isPouring = true
assert(canisters.getDrumPourBlockKey(oil, item, 1, player) == nil)
handSpec.bungPalletId = 12
assert(canisters.getDrumPourBlockKey(oil, item, 1, player) == busyText)
handSpec.isPouring, handSpec.pourRequested, handSpec.pourRequestVehicle, handSpec.pourRequestDrumIndex = false, nil, nil, nil
handSpec.bungPalletId, handSpec.bungIndex = nil, nil
item.isServer, state.refillActive = true, false

-- If the start request raced a pump, the server sends the same warning using
-- the existing five-bit feedback stream.
local feedbackStream = {}
local connection = {getIsServer = world.toClient.getIsServer,
    sendEvent = function(self, event) event:writeStream(feedbackStream, self) end}
assert(refill.begin(item, hose, station, 7, false))
assert(not canisters.startPourServer(player, handTool, item, connection, 1))
g_currentMission.warning = nil
ADS_CanisterEvent.emptyNew():readStream(feedbackStream, world.toServer)
assert(feedbackStream.cursor == #feedbackStream and g_currentMission.warning == busyText)
refill.finish(hose)

assert(canisters.startPourServer(player, handTool, item, nil, 1))
local addOil = ADS_WasteOilGenerator.addOilServer
ADS_WasteOilGenerator.addOilServer = function() return 0 end
canisters.updatePourServer(handTool, step)
world.near(canister:getFillUnitFillLevel(1), 8)
world.near(state.liters, movedPerStep)
assert(not handSpec.isPouring and not refill.isBusy(item))
ADS_WasteOilGenerator.addOilServer = addOil
assert(canisters.startPourServer(player, handTool, item, nil, 1))
canisters.updatePourServer(handTool, step)
assert(state.liters > movedPerStep and #loadHistory == 4)
world.near(state.liters + canister:getFillUnitFillLevel(1), 8 + movedPerStep)
player.inVehicle = true
canisters.updatePourServer(handTool, step)
assert(not handSpec.isPouring and not used.isSourceReserved(canister, 1))

-- Returning a wand after a farm change also stops an active transfer.
player.inVehicle, player.held = false, nil
assert(refill.requestWandServer(item, player, false))
assert(pump.startPumpServer(wand, player, pallet, 2))
player.farmId = 2
assert(refill.requestWandServer(item, player, true), "returning the wand stops a transfer even after a farm change")
assert(not used.isSourceReserved(pallet, 2) and not state.refillActive and not state.pumping)
assert(loadHistory[#loadHistory] == 0)

-- Native holder deletion can remove the hand tool before the generator's
-- own callback runs. The station still owns and settles that reservation.
player.farmId = 1
assert(refill.requestWandServer(item, player, false))
assert(pump.startPumpServer(wand, player, pallet, 2))
assert(state.refillActive and used.isSourceReserved(pallet, 2))
item.spec_handToolHolders, item.isDeleting, wand.isDeleted = nil, true, true
refill.release(item)
assert(not used.isSourceReserved(pallet, 2) and not state.refillActive and not state.pumping)
assert(loadHistory[#loadHistory] == 0)

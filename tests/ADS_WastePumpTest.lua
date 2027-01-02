dofile("scripts/ADS_Units.lua")
-- Waste pump targeting, server ownership, fluid conservation and lease expiry.
g_currentModName, g_currentModDirectory = "ADS", ""
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/items/ADS_UsedFluids.lua")
dofile("scripts/items/ADS_BarrelPallet.lua")
dofile("scripts/items/ADS_PumpBattery.lua")
dofile("scripts/items/ADS_OilDrainCart.lua")
local pump, cfg = ADS_OilDrainCart, ADS_Config.OIL_DRAIN_CART
local gunSpec, cartSpec, palletSpec = "gunSpec", "spec_ADS.adsOilDrainCart", "spec_ADS.adsBarrelPallet"
local oil, fluids = 1, 2
FillType, ToolType = {UNKNOWN = 0}, {UNDEFINED = 1}
CollisionFlag = {STATIC_OBJECT = 1, BUILDING = 2, TREE = 4, VEHICLE = 8, VEHICLE_FORK = 16,
    DYNAMIC_OBJECT = 32, TERRAIN = 64, ROAD = 128}
g_fillTypeManager = {getFillTypeIndexByName = function(_, name) return name == "ADS_USED_OIL" and oil or fluids end}
g_i18n = {getText = function(_, key) return key == "ads_waste_pump_target" and "Drum %d %s/%s %s" or key end}
ADS_OilBarrels = {GUN_SPEC = gunSpec}
ADS_PushCart = {getGunCarrier = function(tool) return tool.spec_tethered ~= nil and tool.spec_tethered.attachedHolder.parent or nil end}
g_time = 0

local function container(capacity, liters, fillType, units)
    local self = {isServer = true, isAddedToPhysics = true, units = {}, customEnvironment = "ADS"}
    for i = 1, units do self.units[i] = {capacity = capacity, liters = liters, fillType = fillType} end
    function self:getFillUnits() return self.units end
    function self:getFillUnitCapacity(index) return self.units[index].capacity end
    function self:getFillUnitFillLevel(index) return self.units[index].liters end
    function self:getFillUnitFillType(index) return self.units[index].fillType end
    function self:setFillUnitFillType(index, fill) self.units[index].fillType = fill end
    function self:getFillUnitFreeCapacity(index) return self.units[index].capacity - self.units[index].liters end
    function self:getFillUnitSupportsToolTypeAndFillType(_, _, fill) return fill == oil or fill == fluids end
    function self:getOwnerFarmId() return 1 end
    function self:addFillUnitFillLevel(farm, index, delta, fill)
        if self.refuse then return 0 end
        if delta > 0 and self.maxAddition ~= nil then delta = math.min(delta, self.maxAddition) end
        local unit = self.units[index]
        assert(farm == 1 and (unit.fillType == fill or unit.liters == 0))
        local after = math.max(0, math.min(unit.capacity, unit.liters + delta))
        if after < 0.00001 then after = 0 end -- native FillUnit normalizes this residue
        local added = after - unit.liters
        unit.liters, unit.fillType = after, after > 0 and fill or FillType.UNKNOWN
        return added
    end
    return self
end

local cart = container(65, 5, fluids, 1)
cart[cartSpec] = {phase = 0}
local pallet = container(200, 100, oil, 2)
local first, second = {x = 0.7, y = 0.6}, {x = 1.3, y = 0.6}
pallet.rootNode = {x = 1, y = 0}
pallet[palletSpec] = {paintedDrums = true, litersPerBarrel = 200,
    barrels = {{collision = first}, {collision = second}}, drums = {{present = true, paint = 1}, {present = true, paint = 1}}}
local player = {rootNode = {x = 0, y = 0}, getIsInVehicle = function() return false end}
player.targeter = {getLastLookRay = function() return 0, 1.6, 0, 1, 0, 0 end}
local gun = {isServer = true, [gunSpec] = {}, spec_tethered = {maximumRange = 6,
    attachedHolder = {parent = cart, holderNode = {x = 0.5, y = 0.6}}},
    getCarryingPlayer = function() return player end, getIsHeld = function() return player.held ~= nil end,
    getIsSynchronized = function() return true end, raiseDirtyFlags = function(self) self.dirty = true end,
    raiseActive = function() end}
function player:getHeldHandTool() return self.held end
player.held = gun
g_currentMission = {accessHandler = {canPlayerAccess = function(_, object) return not object.forbidden end},
    getNodeObject = function(_, node) return node == pallet.rootNode and pallet or nil end,
    connectionsToPlayer = {}}
function entityExists(node) return node ~= nil end
function getParent() return 0 end
function getWorldTranslation(node) return node.x, node.y, 0 end
function worldToLocal(node, x, y, z) return x - node.x, y - node.y, z end
local aimed, obstructed, missingShape = second, false, false
function raycastAll(x, y, z, dx, dy, dz, reach, callback, context)
    if aimed ~= nil then context[callback](context, pallet.rootNode, aimed.x, aimed.y, 0, 1, 0, 1, 0, 0,
        not missingShape and aimed or nil) end
    if obstructed then context[callback](context, {}, 0, 1, 0, 0.5) end
end
local spec = gun[gunSpec]
local function step(ms)
    g_time = g_time + ms
    pump.updatePumpServer(gun, ms)
end

-- The standard cart's pump runs only on mains.
local powered, needsPower = false, true
ADS_MainsCord = {
    getIsPowered = function(vehicle) return not needsPower or vehicle ~= cart or powered end,
    isPowerRequired = function() return needsPower end,
    flushCharge = function() end
}
pump.requestPumpStart(gun, cart)
assert(not spec.isPouring and spec.actionNoticeText == "ads_pump_noPower", "an unplugged cart does not pump")
assert(not pump.startPumpServer(gun, player, pallet, 2), "the server refuses it as well")
powered = true
pump.requestPumpStart(gun, cart)
assert(spec.isPouring)
powered = false
step(100)
assert(not spec.isPouring and cart.units[1].liters == 5, "unplugging stops the pump")
pump.requestPumpStop(gun)

local battery = cart[cartSpec]
battery.batteryFlag, battery.chargeAh = 1, 12
function cart:raiseDirtyFlags() end
ADS_PumpBattery.setChargeAh(cart, 12)
local function close(actual, expected, message)
    assert(math.abs(actual - expected) < 1e-6, message)
end

obstructed = true
pump.requestPumpStart(gun, cart)
assert(not spec.isPouring, "a nearer obstacle blocks the target")
obstructed, missingShape = false, true
pump.requestPumpStart(gun, cart)
assert(spec.isPouring and spec.wastePump.index == 2, "the hit position identifies a compound drum without a shape ID")
step(60)
assert(cart.units[1].liters == 5)
step(40)
assert(cart.units[1].liters == 4.75 and pallet.units[2].liters == 100.25, "a batched step conserves the full elapsed volume")
close(battery.chargeAh, 12 - 0.25 / 60, "the unplugged battery pump uses charge for the actual transfer")
assert(pallet.units[2].fillType == fluids and pallet.units[1].fillType == oil and pallet.units[1].liters == 100,
    "only the selected oil drum is reclassified")

-- The shared refill panel receives both amounts, and keeps the native prompt.
g_localPlayer = player
Class = function(class) return {__index = class} end
InputHelpDisplay, Vehicle = {drawInputHelpElement = function() end}, {showInfo = function() end}
SpeedMeterDisplay = {draw = function() end}
Utils = {appendedFunction = function(fn) return fn end, overwrittenFunction = function(fn) return fn end}
ADS_Canisters = {getLocalPourDisplay = function() return nil end}
ADS_OilBarrels.getLocalPourDisplay = function() return nil end
local texts = {ads_activity_amount_liters = "%s / %s %s", ads_activity_source_liters = "%s %s",
    ads_activity_source_drain_cart = "Cart %s %s", ads_vs_unit_l = "L"}
g_i18n.getText = function(_, key) return texts[key] or key end
dofile("gui/hud/ADS_Hud.lua")
local hud = {drawActivityPanel = function(self, title, level, _, marks, _, details)
    assert(title == "ads_waste_pump_progress_coolant" and not marks and level == 100.25 / 200)
    assert(details.valueText == string.format("%.1f / 200.0 L", 100.25) and details.source.label == "Cart 65 L")
    assert(details.source.valueText == "4.8 L" and details.source.fraction == 4.75 / 65)
    self.panelDrawn = true
end}
ADS_Main = {hud = hud}
ContextActionDisplay = {CONTEXT_ICON = {ATTACH = 1}}
HUD = {CONTEXT_PRIORITY = {LOW = 1}}
utf8ToUpper = string.upper
local promptCalls = 0
g_currentMission.hud = {contextActionDisplay = {setContext = function()
    promptCalls = promptCalls + 1
end}}
ADS_Hud.drawCanisterPour(hud)
assert(hud.panelDrawn)
ADS_Hud.showHandActionContext("Drum 2", nil, 1, "Pump", true)
ADS_Hud.showHandActionContext("Another tool", nil, 1, "Use")
assert(promptCalls == 1, "the native waste pump hint survives the active panel")
g_i18n.getText = function(_, key) return key == "ads_waste_pump_target" and "Drum %d %s/%s %s" or key end

aimed = first
pump.updatePumpClient(gun, cart)
assert(not spec.isPouring and spec.wastePumpRequest == nil, "moving the crosshair to the other drum stops pumping")

pump.requestPumpStart(gun, cart)
pallet.refuse = true
local beforeCharge = battery.chargeAh
step(100)
assert(cart.units[1].liters == 4.75 and pallet.units[1].liters == 100 and pallet.units[1].fillType == oil,
    "a rejected addition restores the source and the receiving type")
close(battery.chargeAh, beforeCharge, "a refused deposit uses no charge")
pump.requestPumpStop(gun)
pallet.refuse, cart.refuse = false, true
assert(pump.startPumpServer(gun, player, pallet, 1))
step(100)
assert(not spec.isPouring and pallet.units[1].liters == 100, "a refused withdrawal cannot create waste")
close(battery.chargeAh, beforeCharge, "a refused withdrawal uses no charge")
cart.refuse, pallet.units[1].liters = false, 199.9
assert(pump.startPumpServer(gun, player, pallet, 1))
step(100)
assert(not spec.isPouring and pallet.units[1].liters == 200 and math.abs(cart.units[1].liters - 4.65) < 0.000001,
    "a full drum stops pumping and leaves the excess in the cart")
close(battery.chargeAh, beforeCharge - 0.1 / 60, "a full drum charges for the accepted fraction of the step")

local beforeLiters = cart.units[1].liters
beforeCharge = battery.chargeAh
pallet.maxAddition = 0.125
assert(pump.startPumpServer(gun, player, pallet, 2))
step(100)
close(cart.units[1].liters, beforeLiters - 0.125, "a fill-unit limit returns the unaccepted portion")
close(battery.chargeAh, beforeCharge - 0.125 / 60, "the battery pays for the accepted volume only")
pump.stopPumpServer(gun, player)
pallet.maxAddition = nil

Event = {new = function(mt) return setmetatable({}, mt) end}
Class = function(class) return {__index = class} end
InitEventClass = function() end
dofile("scripts/events/ADS_OilDrainCartEvent.lua")
local net = ADS_OilDrainCartPumpEvent
local function write(stream, value) stream[#stream + 1] = value end
local cursor
local function read(stream) local value = stream[cursor]; cursor = cursor + 1; return value end
NetworkUtil = {writeNodeObject = write, readNodeObject = read}
streamWriteUIntN, streamWriteBool, streamReadUIntN, streamReadBool = write, write, read, read
local connection = {getIsServer = function() return false end}
local pressId, reply = net.REQUEST_MODULUS - 3, nil
function connection:sendEvent(event)
    assert(event.gun == gun and event.action == net.ACTION.REPLY and event.requestId == pressId)
    assert(reply == nil, "only one reply per transition")
    reply = {}
    event:writeStream(reply, self)
end
local function receive(action, sender, expectedReason, drum)
    if action == net.ACTION.START then pressId = (pressId + 1) % net.REQUEST_MODULUS end
    reply = nil
    local stream = {}
    local event = net.emptyNew()
    event.gun, event.action, event.pallet, event.index, event.requestId = gun, action, pallet, drum or 2, pressId
    cursor = 1
    event:writeStream(stream, connection)
    g_currentMission.connectionsToPlayer[connection] = sender
    event:readStream(stream, connection)
    assert(cursor == #stream + 1)
    if action == net.ACTION.START then
        local receiveReply = pump.receivePumpReply
        local decoded
        pump.receivePumpReply = function(tool, id, started, reason)
            assert(tool == gun and id == pressId and started == (expectedReason == nil))
            assert(reason == expectedReason, tostring(reason) .. " instead of " .. tostring(expectedReason))
            decoded = true
        end
        cursor = 1
        net.emptyNew():readStream(reply, {getIsServer = function() return true end})
        assert(decoded and cursor == #reply + 1)
        pump.receivePumpReply = receiveReply
        reply = nil
    else
        assert(reply == nil, "no traffic back for renewal or release")
    end
end
beforeCharge = battery.chargeAh
receive(net.ACTION.START, {}, "ads_waste_pump_accessDenied")
assert(not spec.isPouring, "only the carrying player may start pumping")
close(battery.chargeAh, beforeCharge, "an unauthorized request cannot consume battery charge")
pallet.forbidden = true
receive(net.ACTION.START, player, "ads_waste_pump_accessDenied")
assert(not spec.isPouring, "server denies a pallet without access")
pallet.forbidden = false
player.rootNode.x = -4
receive(net.ACTION.START, player, "ads_waste_pump_outOfReach")
assert(not spec.isPouring, "a distant barrel cannot be reached through a forged target")
player.rootNode.x = 0
do
    local level, charge = pallet.units[2].liters, battery.chargeAh
    pallet.units[2].liters = 200
    receive(net.ACTION.START, player, "ads_waste_pump_full")
    pallet.units[2].liters = level
    battery.chargeAh = nil
    receive(net.ACTION.START, player, "ads_pump_noPower")
    battery.chargeAh = charge
    assert(ADS_UsedFluids.reserveSource(cart, 1, pallet))
    receive(net.ACTION.START, player, "ads_waste_pump_busy")
    ADS_UsedFluids.releaseSource(cart, 1, pallet)
end
receive(net.ACTION.START, player)
assert(spec.isPouring and spec.wastePump.index == 2)
receive(net.ACTION.STOP, {})
assert(spec.isPouring)
local expiresAt = spec.wastePump.expiresAt
g_time = g_time + cfg.PUMP_REQUEST_TIMEOUT_MS - 1
receive(net.ACTION.RENEW, {})
assert(spec.wastePump.expiresAt == expiresAt, "another player cannot renew the pump")
receive(net.ACTION.RENEW, player)
step(100)
assert(spec.isPouring, "an owner heartbeat renews the pump")
close(battery.chargeAh, beforeCharge - 0.25 / 60, "the server debits charge during an authorized transfer")
receive(net.ACTION.STOP, player)
assert(not spec.isPouring, "release stops the server pump")
receive(net.ACTION.START, player)
local before = cart.units[1].liters
beforeCharge = battery.chargeAh
step(cfg.PUMP_REQUEST_TIMEOUT_MS)
assert(not spec.isPouring and cart.units[1].liters == before, "a lost release cannot pump after the lease expires")
close(battery.chargeAh, beforeCharge, "the lease expiry stops battery discharge")
cart.units[1].liters = 0.1
receive(net.ACTION.START, player)
step(100)
assert(not spec.isPouring and cart.units[1].liters == 0, "the pump stops when the source empties")

receive(net.ACTION.START, player, "ads_waste_pump_empty")
cart.units[1].liters, cart.units[1].fillType = 3, oil
aimed = second
-- At 360x the first 100 ms earned 0.024 Ah before the 250 ms cord tick.
-- Starting at 0.15 L above reserve must still allow the entire 0.25 L step.
do
    local oldFlush, previousClock = ADS_MainsCord.flushCharge, ADS_RoomProbe
    local time, last = 0, 0
    ADS_RoomProbe = {gameTimeMs = function() return time end}
    ADS_MainsCord.flushCharge = function(vehicle, now)
        ADS_PumpBattery.rechargeServer(vehicle, (now - last) / 3600000, last, now)
        last = now
    end
    ADS_PumpBattery.setChargeAh(cart, 2.4025)
    ADS_PumpBattery.setChargeSupply(cart, true)
    receive(net.ACTION.START, player)
    time = 36000
    step(100)
    assert(spec.isPouring and not battery.restartBlocked)
    close(cart.units[1].liters, 2.75, "credit pending charge before limiting delivery")
    close(battery.chargeAh, 2.4025 + 0.024 - 0.25 / 60, "account once for charge and pump draw")
    receive(net.ACTION.STOP, player)
    ADS_PumpBattery.setChargeSupply(cart, false)
    ADS_MainsCord.flushCharge, ADS_RoomProbe = oldFlush, previousClock
    cart.units[1].liters = 3
end
ADS_PumpBattery.setChargeAh(cart, 2.4 + 0.125 / 60)
receive(net.ACTION.START, player)
step(100)
close(cart.units[1].liters, 3 - 0.125, "the final step stops at the remaining battery budget")
close(battery.chargeAh, 2.4, "the pump stops at the battery reserve")
assert(not spec.isPouring and battery.restartBlocked, "the reserve cutoff stops the active pump")
receive(net.ACTION.START, player, "ads_drainCart_batteryEmpty")
pump.requestPumpStart(gun, cart)
assert(not spec.isPouring and spec.actionNoticeText == "ads_drainCart_batteryEmpty")
powered = true
ADS_PumpBattery.setChargeSupply(cart, true)
ADS_PumpBattery.setChargeAh(cart, 2.5)
receive(net.ACTION.START, player, "ads_drainCart_batteryRecovering")
pump.requestPumpStart(gun, cart)
assert(not spec.isPouring and spec.actionNoticeText == "ads_drainCart_batteryRecovering")
-- The first listen-host press after a time skip must reach the server
-- before the next scheduled cord update.
local priorFlush = ADS_MainsCord.flushCharge
ADS_MainsCord.flushCharge = function(vehicle)
    ADS_PumpBattery.rechargeServer(vehicle, 0.1, 0, 360000)
end
pump.requestPumpStart(gun, cart)
ADS_MainsCord.flushCharge = priorFlush
close(battery.chargeAh, 2.74, "pending charge was settled exactly once on the first press")
assert(spec.isPouring and spec.actionNoticeText == nil, "recharging past the restart threshold restores pumping")
pump.requestPumpStop(gun)
powered = false
ADS_PumpBattery.setChargeSupply(cart, false)

ADS_PumpBattery.setChargeAh(cart, 2.4)
needsPower = false
pump.requestPumpStart(gun, cart)
assert(spec.isPouring, "turning off equipment power requirements bypasses the discharged battery")
beforeLiters = cart.units[1].liters
step(100)
close(cart.units[1].liters, beforeLiters - 0.25, "pumping runs at its normal rate while requirements are disabled")
close(battery.chargeAh, 2.4, "the power setting bypasses battery consumption")
pump.requestPumpStop(gun)
needsPower = true
pump.requestPumpStart(gun, cart)
assert(not spec.isPouring and spec.actionNoticeText == "ads_drainCart_batteryEmpty",
    "re-enabling power requirements restores the existing battery cutoff")

-- A drain pan held in a firm grip pours through the same transfer at its own rate,
-- and stops once it is no longer held (put down: no longer parked).
dofile("scripts/items/ADS_DrainPanHandTool.lua")
local pan = container(18, 10, oil, 1)
pan.isPanVehicle = true
local parked = true
powered = false -- neither the pan nor a station's hose depends on the cart's cord
ADS_DrainPan = {isPan = function(vehicle) return vehicle ~= nil and vehicle.isPanVehicle == true end}
ADS_Canisters.isParked = function(vehicle) return vehicle == pan and parked end
local panTool = {isServer = true, ["spec_ADS.adsDrainPanHandTool"] = {}, ["spec_ADS.adsCanisterHandTool"] = {vehicle = pan},
    getCarryingPlayer = function() return player end, getIsHeld = function() return player.held ~= nil end,
    raiseDirtyFlags = function(self) self.dirty = true end, raiseActive = function() end}
local panSpec = panTool["spec_ADS.adsDrainPanHandTool"]
player.held = panTool
pallet.units[2].liters, pallet.units[2].fillType = 0, FillType.UNKNOWN
aimed, missingShape = second, false
pump.requestPumpStart(panTool, pan)
assert(panSpec.isPouring and panSpec.wastePump.index == 2 and spec.wastePump == nil,
    "the held pan pours into the aimed drum with its own state")
g_time = g_time + 100
pump.updatePumpServer(panTool, 100)
local poured = cfg.PAN_POUR_LITERS_PER_SECOND * 0.1
assert(math.abs(pan.units[1].liters - (10 - poured)) < 1e-6 and math.abs(pallet.units[2].liters - poured) < 1e-6
    and pallet.units[2].fillType == oil, "used oil from the pan goes into the empty drum at the pan rate")
close(battery.chargeAh, 2.4, "manual pouring works with the cart discharged and cannot draw its charge")
local display = pump.getLocalPourDisplay()
assert(display ~= nil and display.sourceKind == "drainPan" and display.sourceCapacity == 18
    and math.abs(display.sourceLiters - (10 - poured)) < 1e-6, "the refill panel names the pan as the source")
parked = false
g_time = g_time + 100
pump.updatePumpServer(panTool, 100)
assert(not panSpec.isPouring and math.abs(pan.units[1].liters - (10 - poured)) < 1e-6,
    "a pan that was put down stops pouring")
-- The client pose lifts the portable pan before opening a wide, vertical stream.
local pose = ADS_Config.HAND_TOOLS.DRAIN_PAN
local pivot = {x = 0, y = 0.3, z = 0, rx = 0, ry = 0, rz = 0}
local fluid = {material = "green"}
local fluidCopy = {material = "brown"}
local shown
I3DUtil = {indexToObject = function(_, key) return pivot end}
function getTranslation(node) return node.x or 0, node.y or 0, node.z or 0 end
function setTranslation(node, x, y, z) node.x, node.y, node.z = x, y, z end
function getRotation(node) return node.rx, node.ry, node.rz end
function setRotation(node, x, y, z) node.rx, node.ry, node.rz = x, y, z end
function getScale() return 1, 1, 1 end
function setScale() end
function getVisibility() return true end
function setVisibility() end
function getMaterial(node) return node.material end
function setMaterial(node, material) node.material = material end
adsCanisterHandTool = {
    updatePourStream = function(_, isFlowing, key, radius, speed)
        shown = isFlowing
        if isFlowing then
            assert(key == "coolant" and radius > 0.011 and speed == 0,
                "the portable pan uses a thicker, vertical coolant stream")
        end
        return isFlowing
    end,
    resetPourStream = function() shown = false end
}
g_localPlayer = nil
panTool.isServer, panTool.isClient = false, true
panTool.getNextDirtyFlag = function() return 1 end
local hand = ADS_DrainPanHandTool
hand.onLoad(panTool)
panSpec.visualRoot, panSpec.fluidSource, panSpec.fluidCopy = {}, fluid, fluidCopy
panSpec.isPouring, panSpec.pourConsumableKey = true, "coolant"
hand.onUpdate(panTool, pose.POUR_POSE_DURATION_MS * pose.LIFT_PHASE)
assert(pivot.y >= 0.7 and math.abs(pivot.rx) < 1e-6 and not shown, "the pan lifts before it tips")
assert(fluidCopy.material == "green", "the held copy follows the source material")
hand.onUpdate(panTool, pose.POUR_POSE_DURATION_MS)
assert(pivot.y >= 0.7 and pivot.rx > 0.5 and shown, "the lifted pan tips before the stream appears")
hand.onHeldEnd(panTool)
assert(pivot.y == 0.3 and pivot.rx == 0 and not shown, "putting the pan away resets its pose and stream")
-- Station hoses use the selected cassette for both directions.
dofile("scripts/items/ADS_FieldServiceSkid.lua")
local skid = container(40, 0, FillType.UNKNOWN, 7)
local skidSpecName = "spec_ADS.adsFieldServiceSkid"
skid[skidSpecName] = {toolOutlets = {}, stowedHoses = {}}
skid.getLastSpeed = function(self) return self.speed or 0 end
function skid:getFillUnitSupportsToolTypeAndFillType(index, _, fill)
    return (index == 6 or index == 7) and (fill == oil or fill == fluids)
end
local function skidTool(holderType)
    return {
        isServer = true,
        [gunSpec] = {isWastePickup = true, dirtyFlag = 1},
        spec_tethered = {maximumRange = 6, attachedHolder = {
            parent = skid, holderType = holderType, holderNode = {x = 0.5, y = 0.6}
        }},
        getCarryingPlayer = function() return player end,
        getIsHeld = function(self) return player.held == self end,
        raiseActive = function() end,
        raiseDirtyFlags = function() end
    }
end
local oilHose = skidTool("ADSSKIDWASTE_OIL")
local coolantHose = skidTool("ADSSKIDWASTE_COOLANT")
local oilSpec, coolantSpec = oilHose[gunSpec], coolantHose[gunSpec]
local _, _, oilIndex = ADS_FieldServiceSkid.getWasteToolSupply(oilHose)
local _, _, coolantIndex = ADS_FieldServiceSkid.getWasteToolSupply(coolantHose)
assert(oilIndex == 6 and coolantIndex == 7, "the holder alone selects the cassette")

g_localPlayer = player
pan.rootNode = {x = 1, y = 0}
cart.rootNode = {x = 1.25, y = 0}
pan.units[1].liters, pan.units[1].fillType = 5, oil
cart.units[1].liters, cart.units[1].fillType = 12, fluids
local regularRaycast = raycastAll
local drainAim = pan
function raycastAll(x,y,z,dx,dy,dz, reach,callback,context)
    if drainAim ~= nil then
        local root = drainAim.rootNode
        context[callback](context, root, root.x, root.y, 0, 1, 0, 1, 0, 0, root)
    else
        regularRaycast(x,y,z,dx,dy,dz,reach,callback,context)
    end
end
g_currentMission.getNodeObject = function(_, node)
    if node == pan.rootNode then return pan end
    if node == cart.rootNode then return cart end
    if node == pallet.rootNode then return pallet end
end
local text = g_i18n.getText
function g_i18n:getText(key)
    if key == "ads_skid_waste_target" then return "Tank %s/%s %s" end
    return text(self, key)
end

player.held = coolantHose
pump.requestPumpStart(coolantHose)
local stepLiters = cfg.PUMP_LITERS_PER_SECOND * cfg.PUMP_STEP_MS / 1000
assert(coolantSpec.isPouring and coolantSpec.wasteTaking and coolantSpec.actionNoticeText == nil)
pump.updatePumpServer(coolantHose, cfg.PUMP_STEP_MS)
assert(skid.units[7].fillType == oil and math.abs(skid.units[7].liters - stepLiters) < 1e-6
    and skid.units[6].liters == 0, "the upper cassette can take pure oil")
pump.requestPumpStop(coolantHose)

player.held = oilHose
skid.units[6].liters, skid.units[6].fillType = 39.875, oil
pump.requestPumpStart(oilHose)
assert(oilSpec.isPouring and oilSpec.wasteTaking and pump.getPumpActionKey(oilHose) == "ads_skid_waste_suction_oil")
display = pump.getLocalPourDisplay()
assert(display.sourceKind == "drainPan" and display.capacity == 40
    and math.abs(display.sourceLiters - (5 - stepLiters)) < 1e-6)
pump.updatePumpServer(oilHose, cfg.PUMP_STEP_MS)
assert(not oilSpec.isPouring and skid.units[6].liters == 40
    and math.abs(pan.units[1].liters - (4.875 - stepLiters)) < 1e-6
    and math.abs(skid.units[7].liters - stepLiters) < 1e-6,
    "only free capacity is withdrawn, and only into the selected tank")
pump.requestPumpStop(oilHose)
pump.requestPumpStart(oilHose)
assert(oilSpec.actionNoticeText == "ads_skid_waste_tank_full" and not oilSpec.isPouring)

drainAim = nil
pallet.units[2].liters, pallet.units[2].fillType = 0, FillType.UNKNOWN
pump.requestPumpStart(oilHose)
assert(oilSpec.isPouring and not oilSpec.wasteTaking)
pump.updatePumpServer(oilHose, cfg.PUMP_STEP_MS)
assert(pallet.units[2].fillType == oil and pallet.units[2].liters > 0
    and math.abs(skid.units[6].liters + pallet.units[2].liters - 40) < 1e-6,
    "the same hose pumps the selected tank into the aimed drum")
display = pump.getLocalPourDisplay()
assert(display.sourceKind == "skidWaste" and display.sourceCapacity == 40)
drainAim = pan
g_time = g_time + cfg.PUMP_AIM_INTERVAL_MS
pump.updatePumpClient(oilHose)
assert(not oilSpec.isPouring and oilSpec.wastePumpRequest == nil, "aim changes cancel the transfer rather than reverse it")

player.held = coolantHose
drainAim = cart
pump.requestPumpStart(coolantHose)
assert(coolantSpec.isPouring and coolantSpec.wasteTaking)
skid.refuse = true
pump.updatePumpServer(coolantHose, cfg.PUMP_STEP_MS)
assert(cart.units[1].liters == 12 and math.abs(skid.units[7].liters - stepLiters) < 1e-6
    and pump.getPumpActionKey(coolantHose) == "ads_skid_waste_suction_coolant" and skid.units[7].fillType == oil, "a refused deposit restores volume and preserves the oil classification")
pump.requestPumpStop(coolantHose)
skid.refuse = false
pump.requestPumpStart(coolantHose)
pump.updatePumpServer(coolantHose, cfg.PUMP_STEP_MS)
assert(skid.units[7].fillType == fluids and skid.units[7].liters > stepLiters
    and math.abs(skid.units[7].liters + cart.units[1].liters - (12 + stepLiters)) < 1e-6,
    "adding coolant classifies the whole cassette as mixed waste")
close(battery.chargeAh, 2.4, "station suction can withdraw from a discharged cart without using its pump")
skid.speed = 10
pump.updatePumpServer(coolantHose, cfg.PUMP_STEP_MS)
assert(not coolantSpec.isPouring, "moving the station stops the hose")
pump.requestPumpStop(coolantHose)

skid.speed = 0
drainAim = pan
pump.requestPumpStart(coolantHose)
assert(coolantSpec.isPouring)
local mixedBefore = skid.units[7].liters
pump.updatePumpServer(coolantHose, cfg.PUMP_STEP_MS)
assert(skid.units[7].fillType == fluids and math.abs(skid.units[7].liters - mixedBefore - stepLiters) < 1e-6,
    "adding more oil to mixed waste does not change its type")
pump.requestPumpStop(coolantHose)

player.held = oilHose
drainAim = cart
pump.requestPumpStart(oilHose)
assert(oilSpec.isPouring)
pump.updatePumpServer(oilHose, cfg.PUMP_STEP_MS)
assert(skid.units[6].fillType == fluids and skid.units[6].liters == 40, "the lower cassette can also take coolant")

-- A vehicle drain hose feeds the physically hit drum, using the shared waste
-- conversion rules. A closer obstacle or a foreign farm blocks interception.
do
    pallet.units[1] = {capacity = 200, liters = 0, fillType = FillType.UNKNOWN}
    pallet.units[2] = {capacity = 200, liters = 0, fillType = FillType.UNKNOWN}
    g_currentMission.getNodeObject = function(_, node) return node == pallet.rootNode and pallet or nil end
    local blocked = false
    function raycastAll(x, y, z, dx, dy, dz, reach, callback, context)
        assert(dx == 0 and dy == -1 and dz == 0, "hose intake follows gravity")
        context[callback](context, pallet.rootNode, second.x, second.y, 0, 0.4, 0, 1, 0, 0, second)
        if blocked then context[callback](context, {}, 0, 1, 0, 0.2) end
    end
    local target, drop, index = pump.findWasteStreamReceiver(1.3, 1.2, 0, 2, player)
    assert(target == pallet and drop == 0.4 and index == 2, "the hose selects the second drum")
    assert(pump.collectStreamServer(target, "motorOil", 10, index) == 10)
    assert(pump.collectStreamServer(target, "coolant", 5, index) == 5)
    assert(pallet.units[1].liters == 0 and pallet.units[2].liters == 15 and pallet.units[2].fillType == fluids,
        "mixing applies only to the physically filled drum")
    pallet.getFillUnitSupportsToolTypeAndFillType = function(_, _, _, fill) return fill == oil end
    assert(pump.collectStreamServer(pallet, "coolant", 5, 1) == 0,
        "an oil-only drum rejects coolant")
    blocked = true
    assert(pump.findWasteStreamReceiver(1.3, 1.2, 0, 2, player) == nil, "obstacles stop the gravity stream")
    blocked, pallet.forbidden = false, true
    assert(pump.findWasteStreamReceiver(1.3, 1.2, 0, 2, player) == nil, "drum access is checked on the server")
end

-- Factory drums (no paint) are the same target: empty ones take the waste, fresh
-- fluid keeps it out.
do
    local fresh = 3
    for _, drum in ipairs(pallet[palletSpec].drums) do drum.paint, drum.origin = nil, fresh end
    pallet[palletSpec].paintedDrums, pallet.forbidden = false, false
    pallet.getFillUnitSupportsToolTypeAndFillType = function() return true end
    pallet.units[1] = {capacity = 200, liters = 30, fillType = fresh}
    pallet.units[2] = {capacity = 200, liters = 0, fillType = FillType.UNKNOWN}
    cart.units[1] = {capacity = 65, liters = 20, fillType = oil}
    player.held, powered = gun, true
    ADS_PumpBattery.setChargeAh(cart, 12)
    function raycastAll(x, y, z, dx, dy, dz, reach, callback, context)
        context[callback](context, pallet.rootNode, aimed.x, aimed.y, 0, 1, 0, 1, 0, 0, aimed)
    end
    aimed = first
    local target, index = pump.findWasteDrumTarget(player)
    assert(target == pallet and index == 1, "a factory drum can be aimed at")
    pump.requestPumpStart(gun, cart)
    assert(not spec.isPouring and spec.actionNoticeText == "ads_waste_drum_fresh_fluid", "the hint names the fresh fluid")
    receive(net.ACTION.START, player, "ads_waste_drum_fresh_fluid", 1)
    aimed = second
    pump.requestPumpStart(gun, cart)
    assert(spec.isPouring and spec.actionNoticeText == nil)
    step(100)
    pump.requestPumpStop(gun)
    assert(pallet.units[2].fillType == oil and pallet.units[2].liters > 0
        and math.abs(pallet.units[2].liters + cart.units[1].liters - 20) < 1e-6, "the drain cart empties into a factory drum")
    assert(pump.collectStreamServer(pallet, "motorOil", 5, 2) == 5, "the vehicle's drain hose too")
    assert(pump.collectStreamServer(pallet, "motorOil", 5, 1) == 0 and pallet.units[1].liters == 30)
end

-- The OD-65 can use its own pump to feed the WO-8 filler. The filler limits
-- the accepted amount and reserves the source until the transfer stops.
do
    dofile("scripts/items/ADS_WasteOilRefill.lua")
    FarmManager = {SPECTATOR_FARM_ID = 0}
    ADS_WallMount = {canSeeControl = function() return true end}
    player.farmId = 1
    local generator = {isServer = true, rootNode = {x = 0.9, y = 0}, getOwnerFarmId = function() return 1 end,
        raiseDirtyFlags = function(_, flag) assert(flag == 1) end}
    local capacity = ADS_WasteOilRefill.getCapacity()
    local state = {hatchOpen = true, fillingNode = {x = 0.9, y = 1.6}, liters = capacity - 0.125, flag = 1}
    ADS_WasteOilGenerator = {
        instances = {[generator] = state},
        getState = function(placeable) return placeable == generator and state or nil end,
        addOilServer = function(placeable, liters)
            assert(placeable == generator)
            state.liters = state.liters + liters
            return liters
        end,
        setPumpServer = function() error("using the filler must not start the WO-8 suction pump") end
    }
    player.held = oilHose
    oilSpec.isPouring, oilSpec.wasteTaking, oilSpec.pourCapacity = true, true, 40
    oilSpec.wastePumpRequest = {pallet = generator, index = 1, taking = false}
    assert(pump.getLocalPourDisplay() == nil, "old suction data cannot read a WO-8 filler as a drain cart")
    oilSpec.isPouring, oilSpec.wasteTaking, oilSpec.wastePumpRequest = false, nil, nil
    player.held = gun
    local function expectFillerBlock(expected)
        local started, reason = pump.startPumpServer(gun, player, generator, 1)
        assert(not started and reason == expected, tostring(reason))
    end
    state.hatchOpen = false
    expectFillerBlock("ads_waste_pump_unavailable")
    state.hatchOpen, state.busy = true, true
    expectFillerBlock("ads_waste_pump_busy")
    state.busy, player.farmId = false, 2
    expectFillerBlock("ads_waste_pump_accessDenied")
    player.farmId, player.rootNode.x = 1, 25
    expectFillerBlock("ads_waste_pump_outOfReach")
    player.rootNode.x = 0
    local originalGetText = g_i18n.getText
    function g_i18n:getText(key)
        if key == "ads_activity_amount_liters" then return "%s/%s %s" end
        return originalGetText(self, key)
    end
    cart.units[1] = {capacity = 65, liters = 5, fillType = oil}
    powered = false
    ADS_PumpBattery.setChargeAh(cart, 12)
    pump.requestPumpStart(gun, cart)
    assert(spec.isPouring and spec.wastePump.generator and ADS_UsedFluids.isSourceReserved(cart, 1))
    step(100)
    close(state.liters, capacity, "the OD-65 fills the last 0.125 L of the WO-8's tank")
    close(cart.units[1].liters, 5 - 0.125, "the cart retains the excess")
    close(battery.chargeAh, 12 - 0.125 / 60, "the WO-8 filler uses the cart battery for accepted oil only")
    assert(not spec.isPouring and not ADS_UsedFluids.isSourceReserved(cart, 1))
    pump.requestPumpStop(gun)
end

print("ADS_WastePumpTest: PASS")

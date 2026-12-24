-- Waste pump targeting, server ownership, fluid conservation and lease expiry.
g_currentModName, g_currentModDirectory = "ADS", ""
dofile("scripts/ADS_Config.lua")
dofile("scripts/items/ADS_UsedFluids.lua")
dofile("scripts/items/ADS_BarrelPallet.lua")
dofile("scripts/items/ADS_OilDrainCart.lua")
local pump, cfg = ADS_OilDrainCart, ADS_Config.OIL_DRAIN_CART
local gunSpec, cartSpec, palletSpec = "gunSpec", "spec_ADS.adsOilDrainCart", "spec_ADS.adsBarrelPallet"
local oil, fluids = 1, 2
FillType, ToolType = {UNKNOWN = 0}, {UNDEFINED = 1}
CollisionFlag = {STATIC_OBJECT = 1, BUILDING = 2, TREE = 4, VEHICLE = 8, VEHICLE_FORK = 16,
    DYNAMIC_OBJECT = 32, TERRAIN = 64, ROAD = 128}
g_fillTypeManager = {getFillTypeIndexByName = function(_, name) return name == "ADS_USED_OIL" and oil or fluids end}
g_i18n = {getText = function(_, key) return key == "ads_waste_pump_target" and "Drum %d %.1f/%.0f" or key end}
ADS_OilBarrels = {GUN_SPEC = gunSpec}
ADS_PushCart = {getGunCarrier = function(gun) return gun.spec_tethered.attachedHolder.parent end}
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
local texts = {ads_activity_amount_liters = "%.2f / %.0f", ads_activity_source_liters = "%.2f",
    ads_activity_source_drain_cart = "Cart %.0f"}
g_i18n.getText = function(_, key) return texts[key] or key end
dofile("gui/hud/ADS_Hud.lua")
local hud = {drawActivityPanel = function(self, title, level, _, marks, _, details)
    assert(title == "ads_waste_pump_progress" and not marks and level == 100.25 / 200)
    assert(details.valueText == "100.25 / 200" and details.source.label == "Cart 65")
    assert(details.source.valueText == "4.75" and details.source.fraction == 4.75 / 65)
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
g_i18n.getText = function(_, key) return key == "ads_waste_pump_target" and "Drum %d %.1f/%.0f" or key end

aimed = first
pump.updatePumpClient(gun, cart)
assert(not spec.isPouring and spec.wastePumpRequest == nil, "moving the crosshair to the other drum stops pumping")

pump.requestPumpStart(gun, cart)
pallet.refuse = true
step(100)
assert(cart.units[1].liters == 4.75 and pallet.units[1].liters == 100 and pallet.units[1].fillType == oil,
    "a rejected addition restores the source and the receiving type")
pump.requestPumpStop(gun)
pallet.refuse, cart.refuse = false, true
assert(pump.startPumpServer(gun, player, pallet, 1))
step(100)
assert(not spec.isPouring and pallet.units[1].liters == 100, "a refused withdrawal cannot create waste")
cart.refuse, pallet.units[1].liters = false, 199.9
assert(pump.startPumpServer(gun, player, pallet, 1))
step(100)
assert(not spec.isPouring and pallet.units[1].liters == 200 and math.abs(cart.units[1].liters - 4.65) < 0.000001,
    "a full drum stops pumping and leaves the excess in the cart")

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
local function receive(action, sender)
    local stream = {}
    local event = net.emptyNew()
    event.gun, event.action, event.pallet, event.index = gun, action, pallet, 2
    cursor = 1
    event:writeStream(stream, connection)
    g_currentMission.connectionsToPlayer[connection] = sender
    event:readStream(stream, connection)
    assert(cursor == #stream + 1)
end
receive(net.ACTION.START, {})
assert(not spec.isPouring, "only the carrying player may start pumping")
pallet.forbidden = true
receive(net.ACTION.START, player)
assert(not spec.isPouring, "server denies a pallet without access")
pallet.forbidden = false
player.rootNode.x = -4
receive(net.ACTION.START, player)
assert(not spec.isPouring, "a distant barrel cannot be reached through a forged target")
player.rootNode.x = 0
receive(net.ACTION.START, player)
assert(spec.isPouring and spec.wastePump.index == 2)
receive(net.ACTION.STOP, {})
assert(spec.isPouring)
g_time = g_time + cfg.PUMP_REQUEST_TIMEOUT_MS - 1
receive(net.ACTION.RENEW, player)
step(100)
assert(spec.isPouring, "an owner heartbeat renews the pump")
receive(net.ACTION.STOP, player)
assert(not spec.isPouring, "release stops the server pump")
receive(net.ACTION.START, player)
local before = cart.units[1].liters
step(cfg.PUMP_REQUEST_TIMEOUT_MS)
assert(not spec.isPouring and cart.units[1].liters == before, "a lost release cannot pump after the lease expires")
cart.units[1].liters = 0.1
receive(net.ACTION.START, player)
step(100)
assert(not spec.isPouring and cart.units[1].liters == 0, "the pump stops when the source empties")

-- The gun of an empty cart sucks the aimed drum out, then pours into another one.
do
    player.held, aimed, missingShape = gun, first, false
    local one, two, tank = pallet.units[1], pallet.units[2], cart.units[1]
    one.liters, one.fillType, two.liters, two.fillType, tank.liters = 80, oil, 100, oil, 0
    local rate = cfg.PUMP_LITERS_PER_SECOND
    local function run(seconds)
        for _ = 1, seconds * 10 do
            step(100)
            pump.updatePumpClient(gun, cart)
        end
    end
    pump.updatePumpClient(gun, cart)
    g_time = g_time + cfg.PUMP_AIM_INTERVAL_MS
    pump.updatePumpClient(gun, cart)
    assert(spec.actionHintText == "Drum 1 80.0/200" and pump.getPumpActionKey(gun) == "ads_skid_waste_suction")
    pump.requestPumpStart(gun, cart)
    assert(spec.isPouring and spec.wasteTaking and spec.wastePump.isDrum)
    run(2)
    assert(spec.isPouring and math.abs(tank.liters - 2 * rate) < 1e-6 and math.abs(one.liters - 80 + 2 * rate) < 1e-6,
        "the first litres do not turn the transfer round")
    local shown = pump.getLocalPourDisplay()
    assert(shown.sourceKind == "wasteDrum" and shown.sourceCapacity == 200 and shown.capacity == 65
        and math.abs(shown.sourceLiters - one.liters) < 1e-6)
    run(30)
    assert(not spec.isPouring and tank.liters == 65 and math.abs(one.liters - 15) < 1e-6, "a full cart stops the pump")
    pump.requestPumpStop(gun)

    aimed = second
    g_time = g_time + cfg.PUMP_AIM_INTERVAL_MS
    pump.updatePumpClient(gun, cart)
    assert(pump.getPumpActionKey(gun) == "ads_waste_pump_action")
    pump.requestPumpStart(gun, cart)
    assert(spec.isPouring and not spec.wasteTaking)
    run(30)
    assert(not spec.isPouring and tank.liters == 0 and math.abs(two.liters - 165) < 1e-6)
    pump.requestPumpStop(gun)

    aimed = first
    pump.requestPumpStart(gun, cart)
    run(10)
    assert(not spec.isPouring and one.liters == 0 and math.abs(tank.liters - 15) < 1e-6, "an empty drum stops the pump")
    pump.requestPumpStop(gun)

    -- Nothing to suck, and never a fresh fluid.
    tank.liters = 0
    pump.requestPumpStart(gun, cart)
    assert(not spec.isPouring and spec.actionNoticeText == "ads_waste_pump_empty")
    one.liters, one.fillType = 50, 9
    local getType = ADS_BarrelPallet.getDrumFillType
    ADS_BarrelPallet.getDrumFillType = function(vehicle, index) return vehicle == pallet and pallet.units[index].fillType or nil end
    pump.requestPumpStart(gun, cart)
    assert(not spec.isPouring and spec.actionNoticeText == "ads_waste_drum_fresh_fluid")
    assert(not pump.startPumpServer(gun, player, pallet, 1), "the server refuses it as well")
    ADS_BarrelPallet.getDrumFillType = getType
    one.liters, one.fillType = 0, FillType.UNKNOWN
end

-- A drain pan held in a firm grip pours through the same transfer at its own rate,
-- and stops once it is no longer held (put down: no longer parked).
dofile("scripts/items/ADS_DrainPanHandTool.lua")
local pan = container(18, 10, oil, 1)
pan.isPanVehicle = true
local parked = true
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
    if key == "ads_skid_waste_target" then return "Tank %.1f/%.0f L" end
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
assert(oilSpec.isPouring and oilSpec.wasteTaking and pump.getPumpActionKey(oilHose) == "ads_skid_waste_suction")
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
    and skid.units[7].fillType == oil, "a refused deposit restores volume and preserves the oil classification")
pump.requestPumpStop(coolantHose)
skid.refuse = false
pump.requestPumpStart(coolantHose)
pump.updatePumpServer(coolantHose, cfg.PUMP_STEP_MS)
assert(skid.units[7].fillType == fluids and skid.units[7].liters > stepLiters
    and math.abs(skid.units[7].liters + cart.units[1].liters - (12 + stepLiters)) < 1e-6,
    "adding coolant classifies the whole cassette as mixed waste")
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

print("ADS_WastePumpTest: PASS")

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
pallet[palletSpec] = {independentWasteDrums = true, barrels = {{collision = first}, {collision = second}}}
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
print("ADS_WastePumpTest: PASS")

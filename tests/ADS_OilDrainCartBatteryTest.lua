-- OD-65 lifecycle with real specialization, battery, cord, socket and grid ledger.
local world = dofile("tests/ADS_DrumFixture.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/items/ADS_UsedFluids.lua")
dofile("scripts/core/ADS_Electricity.lua")
dofile("scripts/items/ADS_PowerOutlet.lua")
dofile("scripts/items/ADS_MainsCord.lua")
dofile("scripts/items/ADS_OilDrainCart.lua")
local Cart, Battery, Cord = ADS_OilDrainCart, ADS_PumpBattery, ADS_MainsCord
local SPEC, CORD = "spec_ADS_TEST.adsOilDrainCart", "spec_ADS_TEST.adsMainsCord"
local hour, now, near = 3600000, 0, world.near
local system = {
    addActivatable = function() assert(not ADS_Utils.isHeadlessServer(), "no dedicated input registration") end,
    removeActivatable = function() end
}
g_currentMission = {isMissionStarted = true, missionInfo = {timeScale = 1}, activatableObjectsSystem = system}
ADS_RoomProbe = {gameTimeMs = function() return now end}
I3DUtil = {indexToObject = function(_, name) if name ~= "oilLevel" then return {} end end}
function entityExists(node) return node ~= nil end
function getTranslation() return 0, 0.8, -0.2 end
function getScale() return 0.017, 0.064, 0.107 end
function getWorldRotation() return 0, 0, 0 end
function setMass(node, mass) node.mass = mass end
function streamWriteFloat32(stream, value) stream[#stream + 1] = {value, "float"} end
function streamReadFloat32(stream)
    stream.cursor = stream.cursor + 1
    assert(stream[stream.cursor][2] == "float")
    return stream[stream.cursor][1]
end

local function cart(design, client, save, tank)
    local capacity = tank == 2 and 90 or 65
    local v = world.container({{capacity = capacity, supportedFillTypes = {[world.ids.ADS_USED_OIL] = true}}}, not client)
    v.configurations.fillUnit = tank
    function v:getFillUnitSupportsToolTypeAndFillType(i, _, fillType) return self:getFillUnitSupportsFillType(i, fillType) end
    function v:getFillUnitFreeCapacity(i) return self:getFillUnitCapacity(i) - self:getFillUnitFillLevel(i) end
    local panel = {name = "odBattery", {name = "odBatteryCharging"}, {name = "odBatteryFull"}}
    for i = 1, 4 do table.insert(panel, {name = "odBatterySegment" .. i}) end
    v.rootNode = {panel, {name = "mainsPlugPoint"}, {name = "mainsCableOutlet"}, mass = 0.045}
    local mass = (design == 2 and 0.051 or 0.045) + (tank == 2 and 0.010 or 0)
    v.components = {{node = v.rootNode, isDynamic = true, defaultMass = mass, lastMass = 0.045}}
    function v:updateMass()
        assert(self.isServer and (design == 2 or tank == 2))
        self.components[1].mass = self.components[1].defaultMass
    end
    v[SPEC], v[CORD], v.xmlFile, v.configurations.design = {}, {}, world.xml(), design
    Cart.onLoad(v, save)
    Cord.onLoad(v)
    Cart.onLoadFinished(v)
    Cart.onRegistered(v)
    return v, v[SPEC]
end

local path = "vehicles.vehicle(0).ADS_TEST.adsOilDrainCart"
local save = {key = "vehicles.vehicle(0)", xmlFile = world.xml()}
local fields = {}
Vehicle = {xmlSchemaSavegame = {register = function(_, kind, name) fields[name] = kind end}}
XMLValueType = {FLOAT = 1, BOOL = 2}
Cart.initSpecialization()
local schema = "vehicles.vehicle(?).ADS_TEST.adsOilDrainCart"
assert(fields[schema .. "#chargeAh"] == 1 and fields[schema .. "#restartBlocked"] == 2)

-- A dedicated host may also set isClient. No gauge or info-box work there.
g_dedicatedServer = {}
local v, spec = cart(2)
assert(spec.chargeAh == 12 and not spec.batteryPanel and not spec.presentation)
Cart.showInfo(v, function() end, {addLine = function() error("headless HUD") end})
near(v.rootNode.mass, 0.051)
g_dedicatedServer = nil
v.isClient = false
Battery.setChargeAh(v, 0)
assert(spec.restartBlocked and spec.chargePercent == 0)
near(Cart.collectStreamServer(v, "motorOil", 65), 65)
near(spec.chargeAh, 2.4)
assert(not Cart.getIsMoving(v) and not Cord.blocksMovement(v))

-- A sleep or save can precede the next cord timer. Persist the unrounded
-- sub-threshold amount, even when the cart is parked with its handle down.
local bank = {rootNode = {}, getOwnerFarmId = function() return 7 end}
local socket = {isServer = true, rootNode = {}, adsPowerOutlet = {node = {}, bank = bank, bankSlot = 2}}
ADS_PowerOutlet.outlets[socket] = true
Cord.setEnds(v, nil, socket)
near(Cord.getToolLoadKW(v), 0)
near(Cord.getLoadKW(v, socket), 0.036)
spec.lowered, spec.progress, spec.distance = true, 1, 0.7
now = hour * 0.05
Cart.saveToXMLFile(v, save.xmlFile, path)
near(save.xmlFile[path .. "#chargeAh"], 2.52)
assert(save.xmlFile[path .. "#restartBlocked"] and spec.chargePercent == 1)
local restored, loaded = cart(2, false, save)
near(loaded.chargeAh, 2.52)
assert(loaded.restartBlocked and not loaded.charging and loaded.lowered and loaded.distance == 0.7)
local standard, bare = cart(1, false, save)
local legacy = cart(nil, false, {key = save.key, xmlFile = world.xml()})
assert(bare.batteryFlag == nil and bare.chargeAh == nil and not Battery.getSpec(legacy))
near(standard.rootNode.mass, 0.045)
assert(#spec.bodyProbes == #bare.bodyProbes + 1)
local stock = {}
Cart.onWriteStream(standard, stock, world.toClient)
assert(#stock == 3, "standard design has only the handle fields")

-- Factory tank and pump power can be selected independently. Only the battery adds stream fields.
for design = 1, 2 do
    local baseStream = {}
    Cart.onWriteStream(design == 2 and restored or standard, baseStream, world.toClient)
    for tank = 1, 2 do
        local testCart, state = cart(design, false, nil, tank)
        near(testCart.rootNode.mass, (design == 2 and 0.051 or 0.045) + (tank == 2 and 0.010 or 0))
        assert((state.batteryFlag ~= nil) == (design == 2))
        near(Cart.collectStreamServer(testCart, "motorOil", 65), 65)
        near(Cart.getStreamRoom(testCart, "motorOil"), tank == 2 and 25 or 0)
        near(Cart.collectStreamServer(testCart, "motorOil", 30), tank == 2 and 25 or 0)
        near(Cart.getStreamRoom(testCart, "motorOil"), 0)
        local stream = {}
        Cart.onWriteStream(testCart, stream, world.toClient)
        assert(#stream == #baseStream)
        Cord.onDelete(testCart)
        Cart.onDelete(testCart)
    end
end

-- Repeated native design changes must not turn a depleted pack into a new one.
-- The removed kit is inert on the server and absent from the standard stream.
do
    local function saveCart(vehicle)
        local file = {key = save.key, xmlFile = world.xml()}
        Cart.saveToXMLFile(vehicle, file.xmlFile, path)
        return file
    end
    local withoutKit = saveCart(standard)
    local stored, inactive = cart(1, false, withoutKit)
    assert(not inactive.batteryFlag and not Battery.getSpec(stored))
    local reinstalled, pack = cart(2, false, saveCart(stored))
    near(pack.chargeAh, 2.52)
    assert(pack.restartBlocked and not pack.charging and pack.lowered and pack.distance == 0.7)
    local equipped, first = cart(2, false, saveCart(legacy))
    assert(first.chargeAh == 12 and not first.restartBlocked, "a first installation starts full")
    Battery.setChargeAh(equipped, 6.12345)
    local removed = cart(1, false, saveCart(equipped))
    local again, partial = cart(2, false, saveCart(removed))
    near(partial.chargeAh, 6.12345)
    assert(not partial.restartBlocked)
    for _, vehicle in ipairs({stored, reinstalled, equipped, removed, again}) do
        Cord.onDelete(vehicle)
        Cart.onDelete(vehicle)
    end
end

-- A late join receives handle and battery. Clients cannot upload either state.
local peer, replica = cart(2, true)
local panel = replica.batteryPanel
local initial = {}
Cart.onWriteStream(v, initial, world.toClient)
Cart.onReadStream(peer, initial, world.toServer)
assert(initial.cursor == #initial and #initial == 6 and replica.lowered and replica.progress == 1)
assert(replica.chargePercent == 1 and replica.restartBlocked and panel.charging.visible and not panel[2].visible)
local invalid = {}
Cart.onWriteStream(peer, invalid, world.toServer)
Cart.onReadStream(v, invalid, world.toClient)
Cart.onWriteUpdateStream(peer, invalid, world.toServer, 255)
Cart.onReadUpdateStream(v, invalid, 0, world.toClient)
assert(#invalid == 0 and invalid.cursor == nil)
Battery.setChargeAh(peer, 12)
assert(replica.restartBlocked)
local function sync(count)
    local delta = {}
    Cart.onWriteUpdateStream(v, delta, world.toClient, v.dirty)
    Cart.onReadUpdateStream(peer, delta, 0, world.toServer)
    assert(delta.cursor == #delta and #delta == count)
    v.dirty = 0
end
v.dirty = 0
now = hour * 0.06
Cord.flushCharge(v)
assert(v.dirty == 0)
sync(2)
now = hour * 0.08
Cord.flushCharge(v)
assert(v.dirty == spec.batteryFlag and spec.batteryFlag ~= spec.dirtyFlag)
sync(5)
assert(replica.chargePercent == 2 and not replica.restartBlocked and panel[2].visible and replica.lowered)
spec.progress, spec.lowered = 0, false
v:raiseDirtyFlags(spec.dirtyFlag)
sync(5)
assert(not replica.lowered and replica.chargePercent == 2)
ADS_Config.ELECTRICAL.EQUIPMENT_NEEDS_POWER = false
Cart.onConfigChanged()
assert(panel.full.visible and not panel.charging.visible)
Cart.showInfo(peer, function() end, {addLine = function() error("hidden when power is disabled") end})
ADS_Config.ELECTRICAL.EQUIPMENT_NEEDS_POWER = true
Cart.onConfigChanged()
assert(not panel.full.visible and panel.charging.visible)
now = hour * 4
Cord.flushCharge(v)
sync(5)
assert(spec.chargeAh == 12 and panel.full.visible and not panel.charging.visible)
local text
Cart.showInfo(peer, function() end, {addLine = function(_, _, value) text = value end})
assert(text == "100%")
now = hour * 15
Cord.flushCharge(v)
near(ADS_Electricity.getReadings()[7].lifetimeKWh, 0.144)
near(Cord.getLoadKW(v, socket), 0)
assert(v.dirty == 0)
for _, vehicle in ipairs({v, restored, peer, standard, legacy}) do
    Cord.onDelete(vehicle)
    Cart.onDelete(vehicle)
end

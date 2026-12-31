-- FD-200 DC: exercise the real gun, FillUnit fixture, cord, socket and grid ledger.
local world = dofile("tests/ADS_DrumFixture.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Electricity.lua")
dofile("scripts/items/ADS_PowerOutlet.lua")
dofile("scripts/items/ADS_MainsCord.lua")

local D, O, Cord, Outlet = ADS_OilDispenser, ADS_OilBarrels, ADS_MainsCord, ADS_PowerOutlet
local SPEC, CORD = O.DISPENSER_SPEC, "spec_ADS_TEST.adsMainsCord"
local hour, now = 3600000, 0
local near = world.near
local player = {rootNode = {x = 0}, farmId = 1, getIsInVehicle = function() return false end}
local message
g_localPlayer, g_time = player, 0
g_currentMission = {isMissionStarted = true, missionInfo = {timeScale = 1},
    showBlinkingWarning = function(_, text) message = text end}
ADS_RoomProbe = {gameTimeMs = function() return now end}
entityExists = function() return true end
getHasShaderParameter = function() return false end

local function cart(design, client, save)
    local supported = {}
    for i in ipairs(world.names) do supported[i] = true end
    local v = world.container({{capacity = 200, supportedFillTypes = supported}}, not client, D.onFillUnitFillLevelChanged)
    v.isClient, v.configurations.design = client, design
    local panel = {name = "fdBattery", {name = "fdBatteryCharging"}, {name = "fdBatteryFull"}}
    for i = 1, 4 do table.insert(panel, {name = "fdBatterySegment" .. i}) end
    v.rootNode = {panel, {name = "mainsPlugPoint"}, {name = "mainsCableOutlet"}}
    v.components = {{node = v.rootNode}}
    v.xmlFile = world.xml({["vehicle.adsOilDispenser#hoseNode"] = {}})
    v[SPEC], v[CORD] = {}, {}
    D.onLoad(v)
    Cord.onLoad(v)
    D.onPostLoad(v, save)
    D.onLoadFinished(v)
    return v, v[SPEC]
end

local function gunFor(v)
    local holder = {parent = v}
    local gun = {[O.GUN_SPEC] = {dirtyFlag = 1}, spec_tethered = {attachedHolder = holder},
        getCarryingPlayer = function() return player end, raiseActive = function() end, raiseDirtyFlags = function() end}
    holder.getSpawnedHandTool = function() return gun end
    v.spec_handToolHolders = {handToolHolders = {holder}}
    return gun, gun[O.GUN_SPEC]
end

local function emptyDrum()
    return world.pallet({places = 1, painted = true})
end

local oil = "ADS_MOTOR_OIL_ORIGINAL"
local function fill(v, name)
    near(v:addFillUnitFillLevel(1, 1, 200, world.ids[name or oil]), 200)
end

-- Refill the same cart until the controller interrupts a partial stroke.
-- Each of the 15 fresh fill types and both waste types uses the actual pump.
local expected = {motorOil = 20, gearOil = 22, transmissionHydraulicOil = 18, hydraulicOil = 16, coolant = 13}
for id, name in ipairs(world.names) do
    local fluid = ADS_Canisters.getContentInfo(id)
    local key = fluid.visualKey or fluid.consumableKey
    local v, spec = cart(2)
    local gun, tool = gunFor(v)
    local total = 0
    assert(spec.chargeAh == 44 and spec.chargePercent == 100)
    for drum = 1, 6 do
        local before = spec.chargeAh
        fill(v, name)
        local target = emptyDrum()
        assert(O.startGunPourServer(player, gun, target, nil, 1))
        assert(spec.chargeAh == before, "drum exchange and holding a gun are free")
        O.updateGunPourServer(gun, 1000)
        near(target:getFillUnitFillLevel(1), ADS_Config.HAND_TOOLS.OIL_GUN_POUR_LITERS_PER_SECOND[key])
        O.updateGunPourServer(gun, 300000)
        assert(not tool.isPouring)
        total = total + target:getFillUnitFillLevel(1)
        if spec.chargePercent == 0 then break end
    end
    near(spec.chargeAh, 8.8)
    near(total, 35.2 * 288 / expected[key], name)
    print(string.format("%s: %.3f L", name, total))
    assert(message == "ads_pump_batteryEmpty")
    assert(not O.startGunPourServer(player, gun, emptyDrum(), nil, 1))
end

-- Compare a sequence of uninterrupted draws against the full-cycle result.
do
    local supply, battery = cart(2)
    local nozzle = gunFor(supply)
    fill(supply)
    local receiver = emptyDrum()
    assert(O.startGunPourServer(player, nozzle, receiver, nil, 1))
    for _, amount in ipairs({10, 50, 100, 200}) do
        local delta = amount - receiver:getFillUnitFillLevel(1)
        O.updateGunPourServer(nozzle, delta * 1000 / 1.5)
        near(receiver:getFillUnitFillLevel(1), amount)
        near(44 - battery.chargeAh, amount * 20 / 288)
        print(string.format("%d L: %.5f Ah (%.2f%% usable)", amount, 44 - battery.chargeAh, (44 - battery.chargeAh) / 0.352))
    end
end

local v, spec = cart(2)
local gun, tool = gunFor(v)
fill(v)
local target = emptyDrum()
assert(O.startGunPourServer(player, gun, target, nil, 1, 1))
target.maxCredit = 0.1
O.updateGunPourServer(gun, 10000)
near(spec.chargeAh, 44 - 0.1 * 6.5 / 28.8, "restricted nozzle, only accepted litres")
O.setGunFlowServer(player, gun, #ADS_Config.HAND_TOOLS.OIL_GUN_FLOW_STEPS)
target.maxCredit = nil
O.updateGunPourServer(gun, 1000)
near(spec.chargeAh, 44 - 0.1 * 6.5 / 28.8 - 1.875 * 23.75 / 360, "live rate change")
local previous = spec.chargeAh
v.refuseDebit = true
O.updateGunPourServer(gun, 100)
assert(not tool.isPouring and spec.chargeAh == previous, "failed transfer does not use charge")
v.refuseDebit = nil

-- One authoritative battery flag. No drum update or churn within a percent.
local copy, replica = cart(2, true)
local panel = replica.batteryPanel
assert(panel.full.visible and not panel.charging.visible)
D.setChargeAh(v, 26.4)
local stream = {}
D.onWriteStream(v, stream, world.toClient)
D.onReadStream(copy, stream, world.toServer)
assert(stream.cursor == #stream and replica.chargePercent == spec.chargePercent)
assert(panel[3].visible and not panel[4].visible and not panel.full.visible)
v.dirty = 0
for i = 1, 10 do D.setChargeAh(v, 26.4 - i * 0.001) end
assert(v.dirty == 0)
D.setChargeAh(v, 8.8)
assert(v.dirty == spec.batteryFlag)
local function sync()
    local delta = {}
    D.onWriteUpdateStream(v, delta, world.toClient, v.dirty)
    D.onReadUpdateStream(copy, delta, 0, world.toServer)
    assert(delta.cursor == #delta and replica.chargePercent == spec.chargePercent and replica.charging == spec.charging)
    v.dirty = 0
end
sync()
assert(panel[1].visible and not panel[2].visible)
D.setChargeAh(copy, 44)
assert(replica.chargePercent == 0)
ADS_Config.ELECTRICAL.EQUIPMENT_NEEDS_POWER = false
D.onConfigChanged()
assert(panel.full.visible and O.startGunPourServer(player, gun, target, nil, 1))
O.updateGunPourServer(gun, 1000)
assert(tool.isPouring and spec.chargeAh == 8.8)
ADS_Config.ELECTRICAL.EQUIPMENT_NEEDS_POWER = true
D.onConfigChanged()
O.updateGunPourServer(gun, 1000)
assert(not tool.isPouring and not panel.full.visible and spec.chargeAh == 8.8)

-- A multi-socket extension bills the owner. Mission time includes a sleep,
-- disconnection, a tariff boundary and the unused tail after reaching full.
local bank = {rootNode = {}, getOwnerFarmId = function() return 7 end}
local socket = {isServer = true, rootNode = {}, adsPowerOutlet = {node = {}, bank = bank, bankSlot = 2}}
Outlet.outlets[socket] = true
local function reading() return ADS_Electricity.getReadings()[7] end
local function advance(hours)
    now = now + hours * hour
    Cord.update(250)
end
Cord.setEnds(v, nil, socket)
sync()
assert(panel.charging.visible and not O.startGunPourServer(player, gun, target, nil, 1))
near(reading().kw, 0.0352)
advance(3)
sync()
assert(panel[2].visible and not panel[3].visible)
near(spec.chargeAh, 15.84)
now = now + 0.75 * hour
Cord.setEnds(v, nil, nil)
near(spec.chargeAh, 17.6)
advance(10)
near(spec.chargeAh, 17.6)
assert(not spec.charging)
Cord.setEnds(v, nil, socket)
advance(11)
near(reading().kWh, 0.0352 * 14.75)
advance(0.25)
near(spec.chargeAh, 44)
sync()
assert(panel.full.visible and not panel.charging.visible)
v.dirty = 0
advance(30)
ADS_Electricity.flushAll()
near(reading().kw, 0)
near(reading().lifetimeKWh, 0.528)
assert(v.dirty == 0)
print(string.format("Charge: %.3f kWh, %.2f game hours", reading().lifetimeKWh, 14.75 + 0.25))
assert(O.startGunPourServer(player, gun, target, nil, 1))
O.updateGunPourServer(gun, 10000)
near(spec.chargeAh, 44 - 15 * 20 / 288)
near(reading().kw, 0.0352)
advance(1)
O.stopGunPourServer(gun)
Cord.setEnds(v, nil, nil)
near(reading().lifetimeKWh, 0.528 + 15 * 20 / 288 * 0.015, "only DC replenishment billed")

-- A generator can lose power without unplugging, or run out partway
-- through a long tick. No charge during the outage and no grid billing.
local generator = {rootNode = {}, getLastSpeed = function() return 0 end}
local outlet = {isServer = true, rootNode = {}, adsPowerOutlet = {node = {}, generator = generator, powered = false}}
Outlet.outlets[outlet] = true
D.setChargeAh(v, 8.8)
Cord.setEnds(v, nil, outlet)
advance(4)
near(spec.chargeAh, 8.8)
Outlet.setPowered(outlet, true)
assert(spec.charging)
local cutoff = now + 2 * hour
ADS_DieselGenerator = {settlePowerUntil = function(_, t) return math.min(t or now, cutoff) end}
advance(5)
Outlet.setPowered(outlet, false)
near(spec.chargeAh, 8.8 + 2 * 35.2 / 15)
assert(not spec.charging)
ADS_DieselGenerator = nil
Outlet.setPowered(outlet, true)
local _, initial, cut, drop = Outlet.getLoadKW(outlet, 20, now)
near(initial, 0.0352)
near(cut, 13)
near(drop, initial)
advance(20)
near(spec.chargeAh, 44)
near(reading().lifetimeKWh, 0.528 + 15 * 20 / 288 * 0.015)

-- Full vehicle filler: the entire volume spills, drawing the same energy
-- as a successful transfer. The controller caps the final stroke first.
do
    local supply, battery = cart(2)
    local nozzle, nozzleSpec = gunFor(supply)
    local vehicle = {spec_AdvancedDamageSystem = {}}
    fill(supply)
    local spilled = 0
    ADS_FieldDrain = {addOverflowSpillServer = function(_, _, volume) spilled = spilled + volume end}
    ADS_Canisters.getPourPointBlockReason = function() end
    ADS_Canisters.getPourAccessBlockReason = function() end
    ADS_Canisters.isPourTargetEngineRunning = function() return false end
    ADS_Consumables = {
        getFluidServiceKey = function(_, key) return key end, getConsumableState = function() return {} end,
        getFluidRoomLiters = function() return 0, 10, 1 end, addFluidVolume = function() return 0 end,
        raiseDirty = function() end, markDirty = function() end
    }
    supply.refuseDebit = true
    assert(O.startGunPourServer(player, nozzle, vehicle))
    O.updateGunPourServer(nozzle, 2000)
    assert(not nozzleSpec.isPouring and battery.chargeAh == 44 and spilled == 0)
    supply.refuseDebit = false
    D.setChargeAh(supply, 8.8 + 0.5 * 20 / 288)
    assert(O.startGunPourServer(player, nozzle, vehicle))
    O.updateGunPourServer(nozzle, 2000)
    near(spilled, 0.5)
    near(supply:getFillUnitFillLevel(1), 199.5)
    assert(not nozzleSpec.isPouring and battery.chargePercent == 0)
end
Cord.setEnds(v, nil, nil)

-- Save the cart even with no drum. Native configuration gates restoration.
local bare, state = cart(2)
D.setChargeAh(bare, 17.12345)
local save = {key = "vehicles.vehicle(0)", xmlFile = world.xml()}
D.saveToXMLFile(bare, save.xmlFile, save.key .. world.trolleyKey)
local _, loaded = cart(2, false, save)
near(loaded.chargeAh, state.chargeAh)
assert(not loaded.drum.present)
local _, standard = cart(1, false, save)
local _, legacy = cart(nil, false, {key = save.key, xmlFile = world.xml()})
assert(standard.chargeAh == nil and legacy.chargeAh == nil)

-- A remote player's empty warning uses code zero in the existing event.
Class = function(t) return {__index = t} end
Event = {new = function(mt) return setmetatable({}, mt) end}
InitEventClass = function() end
dofile("scripts/events/ADS_OilDispenserEvent.lua")
local packet = {}
local remote = {sendEvent = function(self, event) event:writeStream(packet, self) end}
D.setChargeAh(v, 8.8)
message = nil
assert(not O.startGunPourServer(player, gun, target, remote, 1))
assert(message == nil)
ADS_OilDispenserEvent.emptyNew():readStream(packet, world.toServer)
assert(message == "ads_pump_batteryEmpty" and packet.cursor == #packet)

-- The admin switches power off after a time jump, before the next cord
-- timer. The mobile outlet is independent of the farm meter.
dofile("scripts/events/ADS_SettingsSyncEvent.lua")
local truck = {rootNode = {}, getLastSpeed = function(self) return self.speed or 0 end}
local mobile = {isServer = true, rootNode = {}, adsPowerOutlet = {node = {}, mobile = truck, exterior = true}}
Outlet.outlets[mobile] = true
Cord.setEnds(v, nil, mobile)
advance(1)
truck.speed = 10
advance(1)
assert(not spec.charging)
truck.speed = 0
advance(1)
assert(spec.charging)
now = now + 2 * hour
assert(ADS_SettingsSyncEvent.applyConfigValues({equipmentNeedsPower = false}))
near(spec.chargeAh, 8.8 + 3 * 35.2 / 15)
assert(not spec.charging and Cord.getOutlet(v) == nil)
advance(12)
assert(ADS_SettingsSyncEvent.applyConfigValues({equipmentNeedsPower = true}))
near(spec.chargeAh, 8.8 + 3 * 35.2 / 15)
near(reading().lifetimeKWh, 0.528 + 15 * 20 / 288 * 0.015)


-- At 360x the gun can reach the reserve before the next cord tick. Charge
-- earned in that interval is available to the pump and billed only once.
do
    local supply, battery = cart(2)
    local nozzle, nozzleSpec = gunFor(supply)
    local barrel = emptyDrum()
    fill(supply)
    D.setChargeAh(supply, 8.802)
    Cord.setEnds(supply, nil, socket)
    assert(O.startGunPourServer(player, nozzle, barrel, nil, 1))
    local before = reading().lifetimeKWh
    g_currentMission.missionInfo.timeScale = 360
    now = now + 36000
    O.updateGunPourServer(nozzle, 100)
    near(barrel:getFillUnitFillLevel(1), 0.15, "full stroke before the cord tick")
    near(supply:getFillUnitFillLevel(1), 199.85, "full stroke debited from the drum")
    assert(nozzleSpec.isPouring and not battery.restartBlocked)
    local earnedAh = 35.2 / 15 / 100
    local remainingAh = 8.802 + earnedAh - 0.15 * 20 / 288
    near(battery.chargeAh, remainingAh, "only elapsed charge offsets the pump draw")
    Cord.update(250)
    near(battery.chargeAh, remainingAh, "the cord tick does not credit the same interval again")
    assert(math.abs(reading().lifetimeKWh - before - earnedAh * 0.015) < 1e-8, "one charge billed")
    Cord.setEnds(supply, nil, nil)
    g_currentMission.missionInfo.timeScale = 1
    O.stopGunPourServer(nozzle)
end

-- A well-charged pump can leave periodic settlement to the cord timer.
do
    local supply, battery = cart(2)
    local nozzle = gunFor(supply)
    local barrel = emptyDrum()
    fill(supply)
    D.setChargeAh(supply, 30)
    Cord.setEnds(supply, nil, socket)
    assert(O.startGunPourServer(player, nozzle, barrel, nil, 1))
    local flushCharge, flushes = Cord.flushCharge, 0
    Cord.flushCharge = function(...)
        flushes = flushes + 1
        return flushCharge(...)
    end
    now = now + 100
    O.updateGunPourServer(nozzle, 100)
    Cord.flushCharge = flushCharge
    near(barrel:getFillUnitFillLevel(1), 0.15)
    near(battery.chargeAh, 30 - 0.15 * 20 / 288)
    assert(flushes == 0, "healthy draw does not settle the cord")
    Cord.setEnds(supply, nil, nil)
    O.stopGunPourServer(nozzle)
end

-- Workshop reconfiguration reloads the same vehicle with a different native
-- design. Saving in STANDARD preserves the removed kit on that vehicle.
do
    local function saveCart(vehicle)
        local saved = {key = "vehicles.vehicle(0)", xmlFile = world.xml()}
        D.saveToXMLFile(vehicle, saved.xmlFile, saved.key .. world.trolleyKey)
        return saved
    end

    for _, blocked in ipairs({false, true}) do
        local supply, battery = cart(2)
        D.setChargeAh(supply, 9.12345, blocked)
        assert(battery.restartBlocked == blocked)
        local standard, removed = cart(1, false, saveCart(supply))
        local before = reading().lifetimeKWh
        Cord.setEnds(standard, nil, socket)
        standard.dirty = 0
        advance(1)
        assert(removed.chargeAh == nil and removed.batteryFlag == nil and not removed.charging)
        assert(standard.dirty == 0 and Outlet.getLoadKW(socket) == 0)
        near(reading().lifetimeKWh, before)

        local initial, delta = {}, {}
        D.onWriteStream(standard, initial, world.toClient)
        D.onWriteUpdateStream(standard, delta, world.toClient, 255)
        assert(#initial == 1 and #delta == 2, "STANDARD only sends the empty-drum state")
        local _, reinstalled = cart(2, false, saveCart(standard))
        assert(reinstalled.chargeAh == 9.12345, "reinstallation restores the saved Ah")
        assert(reinstalled.restartBlocked == blocked, "reinstallation restores the restart lock")
        Cord.setEnds(standard, nil, nil)
    end

    local standard = cart(1)
    local _, firstKit = cart(2, false, saveCart(standard))
    local _, newKit = cart(2)
    assert(firstKit.chargeAh == 44 and not firstKit.restartBlocked)
    assert(newKit.chargeAh == 44 and not newKit.restartBlocked)
end

-- One live save schema, including the empty-trolley case. This also catches
-- keys that a permissive XML mock would happily write but FS would ignore.
do
    local fields = {}
    Vehicle = {xmlSchema = {setXMLSpecializationType = function() end, register = function() end},
        xmlSchemaSavegame = {register = function(_, kind, path) fields[path] = kind end}}
    XMLValueType = {FLOAT = 1, BOOL = 2, INT = 3, NODE_INDEX = 4, STRING = 5}
    D.initSpecialization()
    local key = "vehicles.vehicle(?)" .. world.trolleyKey
    assert(fields[key .. "#chargeAh"] == 1 and fields[key .. "#restartBlocked"] == 2)
end

-- A depleted battery cannot short-cycle at the cord tick. Save, disconnect
-- and join mid-recovery. A non-depleted cart can still spend its last 1%.
do
    local supply, battery = cart(2)
    local nozzle = gunFor(supply)
    local barrel = emptyDrum()
    fill(supply)
    D.setChargeAh(supply, 8.8)
    Cord.setEnds(supply, nil, socket)
    for i = 1, 240 do
        now = now + 250
        Cord.update(250)
        assert(not O.startGunPourServer(player, nozzle, barrel, nil, 1))
        assert(message == "ads_pump_batteryRecovering")
    end
    near(barrel:getFillUnitFillLevel(1), 0)
    assert(battery.restartBlocked and battery.chargePercent == 0)
    advance(0.19)
    local join, client = cart(2, true)
    local initial = {}
    D.onWriteStream(supply, initial, world.toClient)
    D.onReadStream(join, initial, world.toServer)
    assert(initial.cursor == #initial and client.chargePercent == 1 and client.restartBlocked and client.charging)
    assert(client.batteryPanel[1].visible and not client.batteryPanel[2].visible)
    local display, originalText = nil, g_i18n.getText
    local function info()
        display = nil
        D.showInfo(join, function() end, {addLine = function(_, label, text)
            assert(label == "ads_fdBattery_label")
            display = text
        end})
        return display
    end
    g_i18n.getText = function(_, key)
        if key == "ads_fdBattery_label" then return key end
        return key .. " %d%%"
    end
    assert(info() == "ads_fdBattery_wait 1%")
    ADS_Config.ELECTRICAL.EQUIPMENT_NEEDS_POWER = false
    D.onConfigChanged()
    assert(info() == nil and client.batteryPanel.full.visible)
    ADS_Config.ELECTRICAL.EQUIPMENT_NEEDS_POWER = true
    D.onConfigChanged()
    assert(not client.batteryPanel.full.visible and not client.batteryPanel[2].visible)
    g_i18n.getText = originalText
    Cord.setEnds(supply, nil, nil)
    assert(not O.startGunPourServer(player, nozzle, barrel, nil, 1) and message == "ads_pump_batteryEmpty")
    local saved = {key = "vehicles.vehicle(1)", xmlFile = world.xml()}
    local path = saved.key .. world.trolleyKey
    D.saveToXMLFile(supply, saved.xmlFile, path)
    local restored, loadedBattery = cart(2, false, saved)
    assert(loadedBattery.restartBlocked)
    near(loadedBattery.chargeAh, battery.chargeAh)
    saved.xmlFile[path .. "#chargeAh"] = 0 / 0
    local _, damaged = cart(2, false, saved)
    assert(damaged.restartBlocked and damaged.chargeAh == 8.8)
    Cord.setEnds(supply, nil, socket)
    now = now + (0.30 - 0.19) * hour - 60000
    -- No cord update in between: start must settle the elapsed charge itself.
    local aim = ADS_Canisters.findPourTarget
    ADS_Canisters.findPourTarget = function() return barrel, 1 end
    O.requestGunPourStart(nozzle)
    ADS_Canisters.findPourTarget = aim
    assert(nozzle[O.GUN_SPEC].isPouring)
    near(battery.chargeAh, 9.504)
    local delta = {}
    D.onWriteUpdateStream(supply, delta, world.toClient, battery.batteryFlag)
    D.onReadUpdateStream(join, delta, 0, world.toServer)
    assert(delta.cursor == #delta and not client.restartBlocked and client.batteryPanel[2].visible)
    O.updateGunPourServer(nozzle, 5000)
    O.stopGunPourServer(nozzle)
    assert(battery.chargeAh < 9.504 and not battery.restartBlocked)
    assert(O.startGunPourServer(player, nozzle, barrel, nil, 1))
    O.updateGunPourServer(nozzle, 5000)
    near(barrel:getFillUnitFillLevel(1), 10.1376)
    assert(battery.restartBlocked and message == "ads_pump_batteryRecovering")
    Cord.onDelete(supply)
    D.onDelete(supply)
    assert(not O.dispensers[supply] and not Cord.appliances[supply] and Cord.getOutlet(supply) == nil)
    advance(1)
    near(battery.chargeAh, 8.8)
end

-- The full lamp stays steady on external power. Actual charging and the
-- electricity ledger must still see every top-up, even within the deadband.
do
    local supply, battery = cart(2)
    Cord.setEnds(supply, nil, socket)
    local before = reading().lifetimeKWh
    supply.dirty = 0
    for i = 1, 80 do
        D.setChargeAh(supply, 43.99)
        assert(battery.chargePercent == 100 and not battery.charging)
        advance(0.01)
        near(battery.chargeAh, 44)
    end
    assert(supply.dirty == 0)
    near(reading().lifetimeKWh - before, 0.012)
    D.setChargeAh(supply, 43.6)
    assert(battery.charging and battery.chargePercent == 99 and supply.dirty == battery.batteryFlag)
    D.setChargeAh(supply, 44)
    D.setChargeAh(supply, 43.99)
    Cord.setEnds(supply, nil, nil)
    assert(not battery.charging and battery.chargePercent == 99)
end

-- Dedicated hosts may also have the client flag. The battery gauge, pump
-- meter, sounds and inspection rows must stay out of server presentation.
do
    g_isDedicatedServer = true
    local headless, battery = cart(2, true)
    headless.isServer = true
    assert(battery.meter == nil and battery.batteryPanel == nil and not battery.presentation)
    D.setChargeAh(headless, 8.8)
    D.setChargeSupply(headless, true)
    D.showInfo(headless, function() end, {addLine = function() error("server HUD") end})
    assert(battery.restartBlocked and battery.charging)
    g_isDedicatedServer = nil
end

-- Native additionalMass is already in defaultMass before onLoadFinished.
-- Simulate its 20 kg materialization threshold and a full subsequent fill.
do
    local previousMass, calls = setMass, 0
    setMass = function(node, value) node.physical = value calls = calls + 1 end
    local function testMass(design, client, preview, extra, expected, updates)
        local vehicle = cart(design, client)
        local component = vehicle.components[1]
        component.isDynamic, component.defaultMass, component.mass, component.lastMass = true, 0.070, 0.070, 0.070
        component.node.physical = 0.070
        if design == 2 then component.defaultMass = component.defaultMass + 0.018 end
        function vehicle:updateMass()
            component.mass = component.defaultMass + extra
            if math.abs(component.lastMass - component.mass) > 0.02 then
                setMass(component.node, component.mass)
                component.lastMass = component.mass
            end
        end
        if preview then vehicle.propertyState = VehiclePropertyState.SHOP_CONFIG end
        calls = 0
        D.onLoadFinished(vehicle)
        near(component.node.physical, expected)
        near(component.lastMass, expected)
        assert(calls == updates)
        if updates > 0 then
            extra = 0.180
            vehicle:updateMass()
            near(component.node.physical, 0.268)
            extra = 0
            vehicle:updateMass()
            near(component.node.physical, 0.088)
        end
    end
    testMass(2, false, false, 0, 0.088, 1)
    testMass(2, false, false, 0.18, 0.268, 1)
    testMass(1, false, false, 0, 0.070, 0)
    testMass(2, true, false, 0, 0.070, 0)
    testMass(2, false, true, 0, 0.070, 0)
    setMass = previousMass
end

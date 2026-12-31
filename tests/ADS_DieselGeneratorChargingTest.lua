-- Exact fuel accounting across independent cord, pump and generator timers.
local world = dofile("tests/ADS_DrumFixture.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Electricity.lua")
dofile("scripts/items/ADS_PowerOutlet.lua")
dofile("scripts/items/ADS_MainsCord.lua")
dofile("scripts/items/ADS_DieselGenerator.lua")
dofile("scripts/items/ADS_MobileCharger.lua")

function entityExists(node) return node ~= nil end
I3DUtil = {indexToObject = function(_, name, mappings) return mappings[name] end}
Class = function(t) return {__index = t} end
Event = {}
InitEventClass = function() end
dofile("scripts/events/ADS_SettingsSyncEvent.lua")

local D, DG, Cord, Outlet, Charger = ADS_OilDispenser, ADS_DieselGenerator, ADS_MainsCord, ADS_PowerOutlet, ADS_MobileCharger
local applySettings = ADS_SettingsSyncEvent.applyConfigValues
local dispenserSpec, generatorSpec = ADS_OilBarrels.DISPENSER_SPEC, "spec_ADS_TEST.adsDieselGenerator"
local cordSpec, chargerSpec = "spec_ADS_TEST.adsMainsCord", "spec_ADS_TEST.adsMobileCharger"
local hour = 3600000
local clock = {currentDay = 1, currentPeriod = 1, dayTime = 0}
g_currentMission = {environment = clock, isMissionStarted = true, missionInfo = {timeScale = 1}}
ADS_RoomProbe = {gameTimeMs = function() return clock.currentDay * 86400000 + clock.dayTime end}
ADS_Config.ENGINE_BLOCK_HEATER.ENABLED = false
ADS_Electricity.startMission()

local function near(actual, expected, message)
    assert(math.abs(actual - expected) < 1e-8, message .. ": " .. actual .. " ~= " .. expected)
end

local function generator(liters)
    local v = world.canister(18)
    local fuel = #world.names + 1
    FillType.DIESEL = fuel
    v:getFillUnitByIndex(1).supportedFillTypes = {[fuel] = true}
    v:addFillUnitFillLevel(1, 1, liters, fuel)
    v[generatorSpec] = {}
    v.i3dMappings = {fuelCap = {}, starterKey = {}, plugMount = {}, plugMount_2 = {}, outletLid = {}, outletLid_2 = {}}
    DG.onLoad(v)
    DG.onPostLoad(v, {xmlFile = world.xml({["vehicle.ADS_TEST.adsDieselGenerator#running"] = true}), key = "vehicle"})
    DG.onRegistered(v)
    return v, Outlet.getGeneratorOutlet(v, 1), Outlet.getGeneratorOutlet(v, 2)
end

local function equip(v, outlet)
    v[cordSpec] = {cordOutlet = v.rootNode, plugPoint = v.rootNode, dirtyFlag = 8}
    Cord.setEnds(v, nil, outlet)
end

local function cart(outlet, chargeAh)
    local v = world.trolley()
    local spec = v[dispenserSpec]
    spec.batteryFlag, spec.chargeAh = 4, chargeAh
    D.setChargeAh(v, chargeAh)
    equip(v, outlet)
    return v, spec
end

local function charger(outlet, chargeAh)
    local v = world.canister(5)
    v[chargerSpec] = {chargeAh = chargeAh, dirtyFlag = 4}
    equip(v, outlet)
    return v, v[chargerSpec]
end

-- Idle diesel plus 15 Wh per accepted amp-hour, at 0.25 L/kWh.
local function expectedFuel(gameMs, acceptedAh)
    return 0.5 * gameMs / hour + acceptedAh * 0.015 * 0.25
end

-- Model the battery debit of a running pump separately from the mains
-- input. The offsets make either scheduler observe a completed charge
-- before the other, including different cutoff times on both sockets.
local function exercise(scale, phase, secondSocket)
    clock.dayTime = 0
    g_currentMission.missionInfo.timeScale = scale
    Cord.update(0)
    local dg, a, b = generator(18)
    local first, firstSpec = cart(a, 44)
    local second, secondSpec
    if secondSocket then second, secondSpec = cart(b, 44) end
    local debitedAh = 0
    DG.updateServer(phase)
    for frame = 1, 400 do
        local dt = 12 + frame % 7
        clock.dayTime = clock.dayTime + dt * scale
        DG.updateServer(dt)
        Cord.update(dt)
        local draw = dt * 20 / hour
        D.setChargeAh(first, firstSpec.chargeAh - draw)
        if second then
            D.setChargeAh(second, secondSpec.chargeAh - draw * 0.37)
            debitedAh = debitedAh + draw * 0.37
        end
        debitedAh = debitedAh + draw
    end
    local beforeRead = dg:getFillUnitFillLevel(1)
    Cord.flushCharge(first)
    local acceptedAh = debitedAh + firstSpec.chargeAh - 44 + (second and secondSpec.chargeAh - 44 or 0)
    assert(acceptedAh > 0 and dg:getFillUnitFillLevel(1) <= beforeRead)
    near(18 - dg:getFillUnitFillLevel(1), expectedFuel(clock.dayTime, acceptedAh), "all accepted charging is billed")
    local settled = dg:getFillUnitFillLevel(1)
    Cord.flushCharge(first)
    if second then Cord.flushCharge(second) end
    near(dg:getFillUnitFillLevel(1), settled, "two reads at the same time share one fuel interval")
    Cord.onDelete(first)
    if second then Cord.onDelete(second) end
    DG.onDelete(dg)
end

for _, scale in ipairs({1, 120, 240, 360, 1000}) do
    for _, phase in ipairs({0, 29, 103, 217}) do
        exercise(scale, phase, false)
        exercise(scale, phase, true)
    end
end

-- A battery that stays full over a long idle period cannot spend that
-- inactive time recharging immediately after the next pump draw.
for _, isMobile in ipairs({false, true}) do
    clock.dayTime = 0
    local outlet = world.canister(5)
    outlet.adsPowerOutlet = {node = outlet.rootNode, mobile = isMobile and outlet or nil, exterior = true}
    Outlet.outlets[outlet] = true
    local v, spec = cart(outlet, 44)
    clock.dayTime = hour
    D.setChargeAh(v, 43)
    Cord.flushCharge(v)
    near(spec.chargeAh, 43, "past idle time cannot cover a new draw")
    clock.dayTime = hour * 1.25
    Cord.flushCharge(v)
    near(spec.chargeAh, 43 + 0.25 * 35.2 / 15, "new interval can recharge normally")
    Cord.onDelete(v)
    Outlet.outlets[outlet] = nil
end

-- Connecting the first charger settles the generator's preceding idle time.
-- Deleting a charging cart reaches the pending powered interval once.
do
    clock.dayTime = 0
    local dg, outlet = generator(18)
    clock.dayTime = hour / 2
    local v, spec = cart(outlet, 30)
    near(dg:getFillUnitFillLevel(1), 17.75, "fuel before the connection")
    clock.dayTime = hour
    v.isDeleting = true
    Cord.onDelete(v)
    assert(Outlet.isFree(outlet) and not Cord.getIsOut(v))
    local acceptedAh = 35.2 / 30
    near(spec.chargeAh, 30 + acceptedAh, "charging through appliance deletion")
    near(18 - dg:getFillUnitFillLevel(1), expectedFuel(hour, acceptedAh), "fuel through appliance deletion")
    clock.dayTime = hour * 2
    ADS_Electricity.prepareSave()
    near(spec.chargeAh, 30 + acceptedAh, "deleted cart no longer charges")
    DG.onDelete(dg)
end

-- Fuel runs out after the first battery fills, before the second can fill.
-- Either socket can initiate this shared partial interval.
for _, settleSecond in ipairs({false, true}) do
    clock.dayTime = 0
    local untilEmpty = hour / 10
    local secondCharge = 35.2 / 150
    local dg, a, b = generator(expectedFuel(untilEmpty, 0.1 + secondCharge))
    local first, firstSpec = cart(a, 43.9)
    local second, secondSpec = cart(b, 43.6)
    clock.dayTime = hour / 4
    Cord.flushCharge(settleSecond and second or first)
    near(dg:getFillUnitFillLevel(1), 0, "shared tank runs out during charging")
    near(firstSpec.chargeAh, 44, "first battery uses its full powered share")
    near(secondSpec.chargeAh, 43.6 + secondCharge, "second battery stops at the common fuel cutoff")
    DG.updateServer(ADS_Config.DIESEL_GENERATOR.FUEL_INTERVAL_MS)
    assert(Cord.getOutlet(first) == a and Cord.getOutlet(second) == b)
    assert(not Outlet.getIsPowered(a) and not Outlet.getIsPowered(b))
    clock.dayTime = hour / 2
    ADS_Electricity.prepareSave()
    near(secondSpec.chargeAh, 43.6 + secondCharge, "powerless outlet cannot charge")
    Cord.onDelete(first)
    Cord.onDelete(second)
    DG.onDelete(dg)
end

-- Different charge currents share the same diesel cutoff. A full OD-65
-- stops drawing before the FD-200, independently of socket and update order.
for _, drainFirst in ipairs({true, false}) do
    clock.dayTime = 0
    local fdCharge = 35.2 / 150
    local dg, a, b = generator(expectedFuel(hour / 10, 0.1 + fdCharge))
    local fd, dispenser = cart(drainFirst and b or a, 30)
    local od = world.canister(65)
    local battery = {chargeAh = 11.9, batteryFlag = 4}
    od["spec_ADS_TEST.adsOilDrainCart"] = battery
    equip(od, drainFirst and a or b)
    clock.dayTime = hour / 4
    Cord.flushCharge(drainFirst and od or fd)
    near(battery.chargeAh, 12, "OD-65 finishes before generator shutdown")
    near(dispenser.chargeAh, 30 + fdCharge, "FD-200 receives the remaining powered interval")
    near(dg:getFillUnitFillLevel(1), 0, "mixed charge cutoff")
    Cord.flushCharge(drainFirst and fd or od)
    near(dispenser.chargeAh, 30 + fdCharge, "no double billing on second socket")
    Cord.onDelete(fd)
    Cord.onDelete(od)
    DG.onDelete(dg)
end

-- The final MC-60 interval is included in both save paths, even when the
-- generator's native tank will serialize before the charger.
do
    clock.dayTime = 0
    local dg, outlet = generator(18)
    local v, spec = charger(outlet, 50)
    clock.dayTime = hour / 2
    ADS_Electricity.prepareSave()
    local xml = world.xml()
    Charger.saveToXMLFile(v, xml, "charger")
    near(xml["charger#chargeAh"], 65, "MC-60 saved charge")
    near(dg:getFillUnitFillLevel(1), 18 - 0.5 * (0.5 + 0.4725 * 0.25), "fuel at the save snapshot")
    ADS_Electricity.prepareSave()
    near(spec.chargeAh, 65, "repeated save does not recharge twice")
    clock.dayTime = hour
    assert(applySettings({equipmentNeedsPower = false}))
    near(spec.chargeAh, 80, "charge settled before the power rule changes")
    near(dg:getFillUnitFillLevel(1), 18 - (0.5 + 0.4725 * 0.25), "fuel through power disable")
    assert(Cord.getOutlet(v) == nil and Outlet.isFree(outlet))
    assert(applySettings({equipmentNeedsPower = true}))
    DG.onDelete(dg)
end

-- A vehicle can receive clamp output independently of charging the MC-60.
-- The other socket also finishes charging during the same final fuel interval.
do
    clock.dayTime = 0
    local dg, a, b = generator(18)
    local mc, mcSpec = charger(a, 85)
    local fd, fdSpec = cart(b, 43)
    local target = {isServer = true, spec_AdvancedDamageSystem = {externalPowerConnection = mc}}
    local hand = {["spec_ADS_TEST.adsHandTools"] = {isMobileChargerCables = true, connectedVehicleA = target}}
    mc.spec_handToolHolders = {handToolHolders = {{getSpawnedHandTool = function() return hand end}}}
    local deliveredAh, outputSince = 0, 0
    ADS_Electrical = {
        getMobileChargerOutputA = function(vehicle, source)
            assert(vehicle == target and source == mc)
            return 10
        end,
        isMobileChargerConnection = function(connection, source) return connection == source end,
        isValidMobileChargerTarget = function(vehicle) return vehicle == target end,
        flushElectricalInterval = function(vehicle)
            assert(vehicle == target)
            local amount = 10 * (clock.dayTime - outputSince) / hour
            deliveredAh, outputSince = deliveredAh + amount, clock.dayTime
            Charger.consumeServer(mc, amount, nil, nil, vehicle)
        end
    }
    clock.dayTime = hour
    ADS_Electricity.prepareSave()
    ADS_Electricity.prepareSave()
    near(fdSpec.chargeAh, 44, "FD-200 fills on another socket")
    near(mcSpec.chargeAh, 100, "MC-60 fills while supplying its vehicle")
    near(deliveredAh, 10, "vehicle output only advances once")
    local outputKWh = (15 + 10) * 0.01575
    near(18 - dg:getFillUnitFillLevel(1), expectedFuel(hour, 1) + outputKWh * 0.25, "input and clamp output are billed once")
    Cord.onDelete(fd)
    Cord.onDelete(mc)
    DG.onDelete(dg)
    ADS_Electrical = nil
end

-- Daily does not use a fuel timer. The current powered interval still ends
-- on save/disable, and an unavailable source cannot add charge.
do
    clock.dayTime = 0
    local daily = {isServer = true, rootNode = {}, speed = 0, getLastSpeed = function(self) return self.speed end}
    daily.adsPowerOutlet = {node = daily.rootNode, mobile = daily, exterior = true}
    Outlet.outlets[daily] = true
    local v, spec = charger(daily, 50)
    clock.dayTime = hour / 2
    ADS_Electricity.prepareSave()
    near(spec.chargeAh, 65, "charger saves its last Daily interval")
    clock.dayTime = hour
    daily.speed = 10
    ADS_Electricity.prepareSave()
    near(spec.chargeAh, 65, "an unavailable Daily supplies no power")
    daily.speed = 0
    clock.dayTime = hour * 1.5
    assert(applySettings({equipmentNeedsPower = false}))
    near(spec.chargeAh, 80, "charger settles against an available Daily before disable")
    assert(Cord.getOutlet(v) == nil and Outlet.isFree(daily))
    assert(applySettings({equipmentNeedsPower = true}))
end

-- While the real OD-65 pump transfers oil at 360x, settle both sockets
-- through fuel exhaustion. Charge only for the powered fraction of step two.
do
    dofile("scripts/items/ADS_UsedFluids.lua")
    dofile("scripts/items/ADS_PushCart.lua")
    dofile("scripts/items/ADS_OilDrainCart.lua")
    clock.dayTime, g_time = 0, 0
    g_currentMission.missionInfo.timeScale = 360
    g_currentMission.accessHandler = {canPlayerAccess = function() return true end}
    local poweredHours = 54 / 3600
    local odInput, fdInput = 2.4 * poweredHours, (35.2 / 15) * poweredHours
    local dg, a, b = generator(expectedFuel(poweredHours * hour, odInput + fdInput))
    local fd, dispenser = cart(a, 30)
    local oil = world.ids.ADS_USED_OIL
    local od = world.container({{capacity = 65, fillLevel = 5, fillType = oil, supportedFillTypes = {[oil] = true}}}, true)
    local battery = {chargeAh = 2.4025, batteryFlag = 4}
    od["spec_ADS_TEST.adsOilDrainCart"] = battery
    od["spec_ADS_TEST.adsPushCart"] = {gunHoseStart = {}}
    g_isDedicatedServer = true
    od.isAddedToPhysics = true
    equip(od, b)
    local pallet = world.pallet({places = 1, painted = true})
    pallet.isAddedToPhysics = true
    function pallet:getFillUnitFreeCapacity(index) return self:getFillUnitCapacity(index) - self:getFillUnitFillLevel(index) end
    function pallet:getFillUnitSupportsToolTypeAndFillType(index, _, fill) return self:getFillUnitSupportsFillType(index, fill) end
    local player = {rootNode = {}, getIsInVehicle = function() return false end}
    local gun = {isServer = true, [ADS_OilBarrels.GUN_SPEC] = {dirtyFlag = 1},
        spec_tethered = {maximumRange = 6, attachedHolder = {parent = od, holderNode = {}}},
        getCarryingPlayer = function() return player end, raiseActive = function() end, raiseDirtyFlags = function() end}
    function player:getHeldHandTool() return gun end
    assert(ADS_OilDrainCart.startPumpServer(gun, player, pallet, 1))
    for step = 1, 3 do
        g_time, clock.dayTime = step * 100, step * 36000
        ADS_OilDrainCart.updatePumpServer(gun, 100)
        Cord.flushCharge(fd)
        local fraction = math.min(step / 1.5, 1)
        near(pallet:getFillUnitFillLevel(1), step * 0.25, "OD-65 keeps pumping after generator cutoff")
        near(od:getFillUnitFillLevel(1), 5 - step * 0.25, "pump volume conserved")
        near(battery.chargeAh, 2.4025 + odInput * fraction - step * 0.25 / 60, "OD-65 charge minus actual pump draw")
        near(dispenser.chargeAh, 30 + fdInput * fraction, "independent FD-200 charge")
    end
    near(dg:getFillUnitFillLevel(1), 0, "last diesel consumed once")
    ADS_OilDrainCart.stopPumpServer(gun)
    Cord.onDelete(fd)
    Cord.onDelete(od)
    DG.onDelete(dg)
end

-- The FD-200 gun can ask the generator to settle before the cord tick.
-- Its last stroke uses the battery and only the fuel-supported recharge.
do
    clock.dayTime, g_time = 0, 0
    g_currentMission.missionInfo.timeScale = 360
    local O = ADS_OilBarrels
    local cutoffMs = 18000
    local earnedAh = (35.2 / 15) * cutoffMs / hour
    local dg, a, b = generator(expectedFuel(cutoffMs, 2 * earnedAh))
    local fd, battery = cart(a, 8.802)
    local second, secondBattery = cart(b, 30)
    local oil = world.ids.ADS_MOTOR_OIL_ORIGINAL
    near(fd:addFillUnitFillLevel(1, 1, 200, oil), 200, "FD-200 drum filled")
    local barrel = world.pallet({places = 1, painted = true})
    local player = {rootNode = {}, farmId = 1, getIsInVehicle = function() return false end}
    local gun = {[O.GUN_SPEC] = {dirtyFlag = 1},
        spec_tethered = {attachedHolder = {parent = fd}},
        getCarryingPlayer = function() return player end, raiseActive = function() end, raiseDirtyFlags = function() end}
    assert(O.startGunPourServer(player, gun, barrel, nil, 1))

    clock.dayTime, g_time = 36000, 100
    O.updateGunPourServer(gun, 100)
    near(barrel:getFillUnitFillLevel(1), 0.15, "first stroke uses the fuel-supported charge")
    near(battery.chargeAh, 8.802 + earnedAh - 0.15 * 20 / 288, "charge stops at fuel exhaustion")
    near(secondBattery.chargeAh, 30 + earnedAh, "both sockets share the generator cutoff")
    near(dg:getFillUnitFillLevel(1), 0, "last diesel consumed by the gun's settlement")
    assert(not battery.restartBlocked)

    clock.dayTime, g_time = 72000, 200
    O.updateGunPourServer(gun, 100)
    Cord.flushCharge(second)
    near(barrel:getFillUnitFillLevel(1), (0.002 + earnedAh) * 288 / 20, "next stroke spends only remaining battery")
    near(battery.chargeAh, 8.8, "final stroke reaches reserve")
    near(secondBattery.chargeAh, 30 + earnedAh, "outage and repeat settlement add no charge")
    assert(battery.restartBlocked and not gun[O.GUN_SPEC].isPouring)
    Cord.onDelete(fd)
    Cord.onDelete(second)
    DG.onDelete(dg)
end

print("Generator charging intervals, shared sockets and MC-60 off-grid settlement passed")

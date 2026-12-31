-- Built-in battery of the mobile charger and the mains cord it shares with the
-- air compressor: consumption, mains metering, plug requests, the power setting,
-- network copies and saves.
-- Run: python tests/run_tests.py ADS_MobileChargerMainsTest.lua
local function near(actual, expected, tolerance, message)
    assert(type(actual) == "number" and math.abs(actual - expected) <= tolerance,
        string.format("%s: expected %s, got %s", message, tostring(expected), tostring(actual)))
end
math.clamp = function(value, minimum, maximum) return math.min(math.max(value, minimum), maximum) end
AdvancedDamageSystem = {isFiniteNumber = function(value)
    return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end}
ADS_Consumables = {isConsumableInstalled = function() return true end, isConsumableApplicable = function() return true end}
ADS_VehiclePerformance = {resolveEffect = function() return nil end}
ADS_VehicleProfile = {hasEngineBlockHeater = function() return true end, getBatteryGradeCapacityAh = function() return 100 end}
ADS_Thermal = {disconnectEngineBlockHeater = function() end}
g_currentModName, g_currentModDirectory = "ADS_TEST", ""
g_dedicatedServer = {} -- the presentation has its own tests

-- World: nodes are tables with a position.
local function node(x, name, children)
    return {x = x, y = 0, z = 0, name = name, children = children or {}}
end
getName = function(n) return n.name end
getNumOfChildren = function(n) return #n.children end
getChildAt = function(n, i) return n.children[i + 1] end
entityExists = function(n) return not n.deleted end
getWorldTranslation = function(n) return n.x, n.y, n.z end
worldToLocal = function(n, x, y, z) return x - n.x, y - n.y, z - n.z end
setVisibility = function() end
setMaterialSlotName = function() end

local gameTimeMs
ADS_RoomProbe = {gameTimeMs = function() return gameTimeMs end}
g_time = 0
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Electrical.lua")
dofile("scripts/core/ADS_FarmGeneration.lua")
dofile("scripts/core/ADS_Electricity.lua")
dofile("scripts/items/ADS_PowerOutlet.lua")
dofile("scripts/items/ADS_PumpBattery.lua")
dofile("scripts/items/ADS_MainsCord.lua")
dofile("scripts/items/ADS_MobileCharger.lua")
ADS_Config.DEBUG = true
math.random = function() return 0.5 end
local C, Outlet, Charger, Cord = ADS_Config.ELECTRICAL, ADS_PowerOutlet, ADS_MobileCharger, ADS_MainsCord
local SPEC, CORD_SPEC = "spec_ADS_TEST.adsMobileCharger", "spec_ADS_TEST.adsMainsCord"
local OUTLET_FARM = 7
assert(C.MOBILE_CHARGER_BATTERY_AH == 100 and ADS_Config.HAND_TOOLS.MAINS_CORD.CABLE_LENGTH_M == 8,
    "the label on the model says 8 m")

local remote = {getIsServer = function() return false end}
local server = {getIsServer = function() return true end}
local function newPlayer(x)
    return {rootNode = node(x), getIsInVehicle = function(self) return self.driving end,
        getHeldHandTool = function(self) return self.tool end, getAreHandsHoldingObject = function(self) return self.carrying end}
end
local player, guest = newPlayer(0), newPlayer(0)
g_localPlayer = player
g_currentMission = {
    time = 0, isMissionStarted = true, missionInfo = {timeScale = 1},
    environment = {weather = {forecast = {getCurrentWeather = function() return {temperature = 25} end}}},
    accessHandler = {canPlayerAccess = function(_, object, person) return object.access == nil or object.access == person end},
    playerSystem = {
        getPlayerByRootNode = function(_, root)
            for _, person in ipairs({player, guest}) do if person.rootNode == root and not person.left then return person end end
        end,
        getPlayerByConnection = function(_, connection) return connection == remote and guest or nil end
    }
}

local function newOutlet(x, id, isClient)
    local outlet = {rootNode = node(x), isServer = not isClient, adsPowerOutlet = {node = node(x), dirtyFlag = 1}, id = id,
        getIsSynchronized = function() return true end, raiseDirtyFlags = function() end,
        getUniqueId = function() return id end, getOwnerFarmId = function() return OUTLET_FARM end}
    Outlet.outlets[outlet] = true
    return outlet
end
local function newCharger(x, isClient, isCompressor, typeName)
    local charger = {typeName = typeName, isServer = not isClient, isClient = false, rootNode = node(x), dirty = 0,
        getIsSynchronized = function() return true end, getNextDirtyFlag = function() return 4 end,
        raiseDirtyFlags = function(self, flag) assert(flag == 4) self.dirty = self.dirty + 1 end,
        raiseActive = function() end, getIsControlled = function(self) return self.pushed end}
    charger.components = {{node = node(x, "root", {node(x, "mainsPlugPoint"), node(x, "mainsCableOutlet"), node(x, "mainsCordStored")})}}
    charger[CORD_SPEC] = {}
    Cord.onLoad(charger)
    if not isCompressor then
        charger[SPEC] = {}
        Charger.onLoad(charger)
    end
    return charger
end

-- ----------------------------------------------------------
--                    CONSUMPTION
-- ----------------------------------------------------------
local charger, outlet = newCharger(0), newOutlet(6, "outlet-a")
local spec = charger[SPEC]
local function meteredKWh(farmId)
    local reading = ADS_Electricity.getReadings()[farmId or OUTLET_FARM]
    return reading and reading.kWh or 0
end
local function tractor(soc, cranking, source)
    return {isServer = true, getIsMotorStarted = function() return false end,
        getMotor = function() return {maxRpm = 2000, getLastModulatedMotorRpm = function() return 2000 end} end,
        spec_AdvancedDamageSystem = {batteryCapacityAh = 150, batterySoc = soc, batteryTempC = 25, extraCurrentPeak = 0,
            isCranking = cranking == true, consumables = {battery = {installed = true, health = 1, tier = "ORIGINAL"}},
            externalPowerConnection = {kind = "mobileCharger", object = source or charger}}}
end
local function solve(vehicle, dt, timeScale)
    g_currentMission.time = g_currentMission.time + dt
    g_currentMission.missionInfo.timeScale = timeScale or 1
    ADS_Electrical.updateBatteryChargingModel(vehicle, dt)
    return vehicle.spec_AdvancedDamageSystem
end
local function gained(state, soc) return state.batteryChargeAh - soc * state.debugData.battery.capacityEffectiveAh end

near(Charger.getAvailableAh(charger), 100, 1e-9, "a new charger is full")
local state = solve(tractor(0.05), 50, 10000)
local given = gained(state, 0.05)
assert(given > 5)
near(100 - Charger.getAvailableAh(charger), given + state.iLoads * 0.05 / 3600, 1e-6, "the charger loses what it delivers")
assert(charger.dirty > 0, "charge changes replicate")

-- Nearly empty: delivery stops exactly at zero, and the target keeps what was left.
spec.chargeAh = 1
state = solve(tractor(0.05), 50, 10000)
near(Charger.getAvailableAh(charger), 0, 1e-9, "never below empty")
near(gained(state, 0.05) + state.iLoads * 0.05 / 3600, 1, 1e-6, "the last ampere-hour arrives")
local dead = tractor(0.05)
state = solve(dead, 50, 10000)
assert(gained(state, 0.05) <= 0 and not ADS_Electrical.hasExternalStartPower(dead), "an empty charger gives nothing")
near(state.debugData.battery.externalCommonNetA, 0, 1e-9, "no output current")
spec.chargeAh = 100
assert(ADS_Electrical.hasExternalStartPower(dead))
local before = Charger.getAvailableAh(charger)
solve(tractor(0.05, true), 1000)
local crankAh = before - Charger.getAvailableAh(charger)
assert(crankAh > 0.02 and crankAh <= C.MOBILE_CHARGER_CRANK_CURRENT_A / 3600 + 1e-6, "cranking uses the battery in real time")

-- A loose battery drains the charger by its own gain as well.
local part = {isServer = true}
local loose = {soc = 0.1, health = 1}
ADS_Canisters = {GRADE_BY_DESIGN_CONFIG = {}}
local pack = {isPack = function(object) return object == part end, getBatteryChargingState = function() return loose end,
    getSelection = function() return 1 end, getChargerSource = function() return charger end,
    setBatteryChargeServer = function(_, soc) loose.soc = soc return true end}
ADS_ConsumablePack = pack
g_currentMission.missionInfo.timeScale = 3600
spec.chargeAh = 50
ADS_Electrical.chargeLooseBatteryServer(part, 0.5)
near(50 - Charger.getAvailableAh(charger), (loose.soc - 0.1) * 100, 1e-6, "loose battery takes its charge from the charger")
do
    local initial = loose.soc
    local amps = ADS_Electrical.getMobileChargerOutputA(part, charger)
    assert(amps > 0 and amps <= C.MOBILE_CHARGER_CHARGE_CURRENT_A)
    assert(ADS_Electrical.getMobileChargerOutputA(part, {}) == 0, "another charger cannot bill this battery")
    loose.soc = 0.995
    assert(ADS_Electrical.getMobileChargerOutputA(part, charger) > 0, "FULL on the display is not the physical cutoff")
    loose.soc = 1
    assert(ADS_Electrical.getMobileChargerOutputA(part, charger) == 0)
    loose.soc = initial
end
spec.chargeAh = 0
local soc = loose.soc
ADS_Electrical.chargeLooseBatteryServer(part, 10)
assert(loose.soc == soc and ADS_Electrical.getMobileChargerReadout(part).currentA == 0)
ADS_ConsumablePack = nil

-- Without "Equipment needs power" the output is free and the stored charge stays.
C.EQUIPMENT_NEEDS_POWER = false
assert(Charger.getAvailableAh(charger) == math.huge and gained(solve(tractor(0.05), 50, 10000), 0.05) > 5)
assert(spec.chargeAh == 0 and not Cord.request(charger, "take"), "no outlet is needed")
C.EQUIPMENT_NEEDS_POWER = true
assert(Charger.getAvailableAh(charger) == 0, "switching the setting off and on charges nothing")
-- Service vehicles are not limited.
assert(Charger.getAvailableAh({}) == math.huge and gained(solve(tractor(0.05, false, {}), 50, 10000), 0.05) > 5)
-- The capacity setting never adds charge.
spec.chargeAh = 30
for _, capacity in ipairs({50, 200, 100}) do
    C.MOBILE_CHARGER_BATTERY_AH = capacity
    Charger.consumeServer(charger, 0)
    assert(Charger.getAvailableAh(charger) == 30)
end
spec.chargeAh = 90
C.MOBILE_CHARGER_BATTERY_AH = 50
assert(Charger.getAvailableAh(charger) == 50)
Charger.consumeServer(charger, 10)
C.MOBILE_CHARGER_BATTERY_AH = 200
assert(Charger.getAvailableAh(charger) == 40)
C.MOBILE_CHARGER_BATTERY_AH = 100
spec.chargeAh = 0
assert(next(ADS_Electricity.getReadings()) == nil, "battery-powered, disabled and service vehicle charging use no mains energy")

-- ----------------------------------------------------------
--                    PLUG
-- ----------------------------------------------------------
local function held() return Cord.getHeld(player) end
player.rootNode.x = 5
assert(not Cord.request(charger, "take"), "the plug is out of reach")
player.rootNode.x = 1
charger.pushed = true
assert(not Cord.request(charger, "take"), "not while someone pushes the charger")
charger.pushed, player.tool = nil, {}
assert(not Cord.request(charger, "take"))
player.tool, charger.access = nil, guest
assert(not Cord.request(charger, "take"))
charger.access = nil
assert(Cord.request(charger, "take") and held() == charger and Cord.getIsOut(charger))
assert(not Cord.getCanBePickedUp(charger, function() return true end) and not Cord.getIsEnterable(charger, function() return true end))
assert(not Cord.requestServer(charger, guest, "take") and not Cord.requestServer(charger, guest, "store"))
assert(Cord.request(charger, "store") and held() == nil and not Cord.getIsOut(charger))
assert(Cord.request(charger, "take"))
assert(not Cord.request(charger, "plug", outlet), "the outlet is out of reach")
player.rootNode.x = 6
assert(not Outlet.canRequest(outlet, player, "take"), "one lead per player")
outlet.adsPowerOutlet.holder = guest
assert(not Cord.request(charger, "plug", outlet), "an outlet with a heater lead is busy")
outlet.adsPowerOutlet.holder = nil
outlet.adsPowerOutlet.mobile, outlet.adsPowerOutlet.exterior = outlet, true
function outlet:getLastSpeed() return 0 end
player.rootNode.z = -1
assert(Cord.canPreviewRequest(charger, player, "plug", outlet) and not Cord.request(charger, "plug", outlet))
outlet.access = guest
assert(not Cord.canPreviewRequest(charger, player, "plug", outlet))
outlet.access = nil
player.rootNode.z = 1
assert(not Cord.canPreviewRequest(charger, player, "plug", outlet))
outlet.adsPowerOutlet.mobile, outlet.adsPowerOutlet.exterior = nil, nil
assert(Cord.request(charger, "plug", outlet) and held() == nil and Cord.getOutlet(charger) == outlet)
outlet.adsPowerOutlet.mobile, outlet.adsPowerOutlet.exterior = outlet, true
player.rootNode.z = -1
assert(Cord.canPreviewRequest(charger, player, "unplug", outlet) and not Cord.request(charger, "unplug", outlet))
outlet.adsPowerOutlet.mobile, outlet.adsPowerOutlet.exterior = nil, nil
player.rootNode.z = 0
assert(outlet.adsPowerOutlet.appliance == charger and not Outlet.canRequest(outlet, player, "take"), "the socket is occupied")
assert(not Outlet.isFree(outlet) and Cord.getIsOut(charger))
local kwPerAmp = C.MOBILE_CHARGER_SOURCE_VOLTAGE_V / (1000 * C.MOBILE_CHARGER_MAINS_EFFICIENCY)
near(Outlet.getLoadKW(outlet), 30 * kwPerAmp, 1e-9, "internal battery only")

-- On mains: full output from an empty battery, which recharges in mission time.
assert(ADS_Electrical.hasExternalStartPower(dead))
state = solve(tractor(0.05), 50, 10000)
given = gained(state, 0.05)
assert(given > 5)
near(meteredKWh(), (given + state.iLoads * 0.05 / 3600) * kwPerAmp, 1e-9, "mains covers the real output Ah")
assert(spec.chargeAh == 0, "the mains carries the output")
local beforeRecharge = meteredKWh()
g_currentMission.missionInfo.timeScale = 3600
Cord.update(249)
assert(spec.chargeAh == 0)
Cord.update(751)
near(spec.chargeAh, C.MOBILE_CHARGER_MAINS_CURRENT_A, 1e-9, "one hour of recharging")
near(meteredKWh() - beforeRecharge, C.MOBILE_CHARGER_MAINS_CURRENT_A * kwPerAmp, 1e-9, "internal battery input")
for _ = 1, 4 do Cord.update(1000) end
assert(spec.chargeAh == 100)
near(meteredKWh() - beforeRecharge, 100 * kwPerAmp, 1e-9, "internal input stops at full capacity")
local fullKWh = meteredKWh()
Cord.update(1000)
near(Outlet.getLoadKW(outlet), 0, 1e-9, "plugged in, charged and idle")
assert(meteredKWh() == fullKWh, "full charge and load queries meter nothing")
do
    local start = meteredKWh()
    -- Starter demand uses the real interval even at accelerated game time.
    local full = solve(tractor(1, true), 1000, 10000)
    local starterAh = math.min(full.iLoads, C.MOBILE_CHARGER_CRANK_CURRENT_A) / 3600
    assert(starterAh > 0)
    near(meteredKWh() - start, starterAh * kwPerAmp, 1e-9, "starter support for one real second")

    start = meteredKWh()
    local nearlyFull = solve(tractor(0.998), 1000, 10000)
    assert(nearlyFull.batterySoc == 1)
    near(meteredKWh() - start, (gained(nearlyFull, 0.998) + nearlyFull.iLoads / 3600) * kwPerAmp,
        1e-9, "external battery input stops at full capacity")

    ADS_ConsumablePack, loose.soc = pack, 0.998
    start = meteredKWh()
    assert(ADS_Electrical.chargeLooseBatteryServer(part, 100) and loose.soc == 1)
    near(meteredKWh() - start, 0.002 * 100 * kwPerAmp, 1e-9, "loose battery input stops at full capacity")

    loose.soc = 0.998
    local setBatteryChargeServer = pack.setBatteryChargeServer
    pack.setBatteryChargeServer = function() return false end
    start = meteredKWh()
    assert(not ADS_Electrical.chargeLooseBatteryServer(part, 100) and loose.soc == 0.998 and meteredKWh() == start,
        "no energy is metered if the loose battery charge is not applied")
    pack.setBatteryChargeServer = setBatteryChargeServer
    ADS_ConsumablePack = nil
end
do
    local target = tractor(0.05)
    local lead = {connectedVehicleA = target}
    local tool = {["spec_ADS_TEST.adsHandTools"] = lead}
    charger.spec_handToolHolders = {handToolHolders = {{getSpawnedHandTool = function() return tool end}}}
    local battery = solve(target, 250)
    local external = battery.debugData.battery.externalCommonNetA
    near(Outlet.getLoadKW(outlet), external * kwPerAmp, 1e-6, "real electrical load and charging")
    spec.chargeAh = 75
    near(Outlet.getLoadKW(outlet), (external + 30) * kwPerAmp, 1e-6, "both charge paths at once")
    spec.chargeAh = 100
    battery.batterySoc, battery.iLoads, battery.iAltAvail = 1, 0, 0
    near(Outlet.getLoadKW(outlet), 0, 1e-9, "two full batteries and no consumers")
    battery.isCranking, battery.iLoads = true, 120
    near(Outlet.getLoadKW(outlet), 120 * kwPerAmp, 1e-9, "actual starter demand, not the display rating")
    -- A large starter and the heater on a *different* machine can overload
    -- the DG7500 even with a fully charged MC60. Use the actual electrical step.
    battery.batteryCapacityAh = C.BATTERY_GRADE_CAPACITY_AH.L
    solve(target, 250)
    local heaterKW = ADS_Config.ENGINE_BLOCK_HEATER.HEATING_KW
    near(Outlet.getLoadKW(outlet) + heaterKW, 7.0125, 1e-8, "large starter and block heater")
    spec.chargeAh = 75
    near(Outlet.getLoadKW(outlet) + heaterKW, 7.485, 1e-8, "also recharging the MC60")
    spec.chargeAh = 100
    battery.batteryTerminalsDisconnected = true
    near(Outlet.getLoadKW(outlet), 0, 1e-9, "isolated terminals")
    battery.batteryTerminalsDisconnected, battery.externalPowerConnection = false, nil
    near(Outlet.getLoadKW(outlet), 0, 1e-9, "stale clamp reference")
    charger.spec_handToolHolders = nil
end
-- Client copy: initial state with late objects, then changes.
local byId = {}
local function write(stream, value) stream[#stream + 1] = value return value end
local function read(stream)
    stream.index = (stream.index or 0) + 1
    assert(stream[stream.index] ~= nil)
    return stream[stream.index]
end
streamWriteBool, streamReadBool, streamReadUIntN = write, read, read
streamWriteUIntN = function(stream, value, bits) assert(value >= 0 and value < 2 ^ bits) write(stream, value) end
NetworkUtil = {writeNodeObject = function(stream, object) write(stream, object.id) end, readNodeObjectId = read,
    getObject = function(id) return byId[id] end, readNodeObject = function(stream) return byId[read(stream)] end}
bit32 = {btest = function(a, b) return a == b end}
outlet.id, player.id, charger.id, guest.id = 11, 12, 13, 14
local copy, outletCopy = newCharger(0, true), newOutlet(6, "outlet-a", true)
local function sync()
    local stream = {}
    Cord.onWriteUpdateStream(charger, stream, remote, 4)
    Charger.onWriteUpdateStream(charger, stream, remote, 4)
    Cord.onReadUpdateStream(copy, stream, 0, server)
    Charger.onReadUpdateStream(copy, stream, 0, server)
    assert(stream.index == #stream, "symmetrical update stream")
end
spec.chargeAh = 40.6
Charger.consumeServer(charger, 0.1)
spec.sentCharge = 81
local initial = {}
Cord.onWriteStream(charger, initial, remote)
Charger.onWriteStream(charger, initial, remote)
Cord.onReadStream(copy, initial, server)
Charger.onReadStream(copy, initial, server)
assert(initial.index == #initial and Cord.getOutlet(copy) == nil and Cord.getIsOut(copy))
near(copy[SPEC].chargeAh, 40.5, 1e-9, "charge is rounded up")

-- The internal battery's last fraction must not light FULL one step early.
do
    local unit, peer = newCharger(0), newCharger(0, true)
    local function transfer(join)
        local stream = {}
        if join then
            Charger.onWriteStream(unit, stream, remote)
            Charger.onReadStream(peer, stream, server)
        else
            Charger.onWriteUpdateStream(unit, stream, remote, 4)
            Charger.onReadUpdateStream(peer, stream, 0, server)
        end
        assert(stream.index == #stream)
        return Charger.getAvailableAh(peer)
    end
    local dirty = unit.dirty
    Charger.consumeServer(unit, 0.1)
    assert(transfer(true) < 100 and unit.dirty > dirty, "99.9 Ah is not FULL on join or after a small discharge")
    dirty = unit.dirty
    Charger.rechargeServer(unit, 1)
    assert(transfer(false) == 100 and unit.dirty > dirty)
    Charger.consumeServer(unit, 0.01)
    assert(transfer(false) < 100)
    Charger.consumeServer(unit, 99.98)
    assert(transfer(false) > 0, "positive charge is not empty")
    Charger.consumeServer(unit, 1)
    assert(transfer(false) == 0)
    Charger.rechargeServer(unit, 49.9 / C.MOBILE_CHARGER_MAINS_CURRENT_A)
    near(transfer(false), 50, 1e-9, "normal half-Ah resolution")
    dirty = unit.dirty
    C.MOBILE_CHARGER_BATTERY_AH = 50
    ADS_Config.notifyConfigValuesChanged()
    assert(unit.dirty > dirty and transfer(false) < 50)
    near(unit[SPEC].chargeAh, 49.9, 1e-9, "capacity change preserves stored charge")
    C.MOBILE_CHARGER_BATTERY_AH = 50.25
    ADS_Config.notifyConfigValuesChanged()
    Charger.rechargeServer(unit, 0.3 / C.MOBILE_CHARGER_MAINS_CURRENT_A)
    assert(transfer(true) < 50.25)
    Charger.rechargeServer(unit, 1)
    assert(transfer(false) == 50.25)
    C.MOBILE_CHARGER_BATTERY_AH = 100
    ADS_Config.notifyConfigValuesChanged()
    Cord.onDelete(unit)
    Cord.onDelete(peer)
end

-- A remote display cannot infer a vehicle's accessory loads from SOC alone.
-- Use the real server solve and a client without an externalPowerConnection.
for _, typeName in ipairs({"ADS_TEST.adsPortableCharger", "ADS_TEST.adsPushableMobileCharger"}) do
    C.EQUIPMENT_NEEDS_POWER = false
    local unit = newCharger(0, false, false, typeName)
    local peer = newCharger(0, true, false, typeName)
    local target, replica = tractor(0.95, false, unit), tractor(0.95, false, peer)
    replica.isServer, replica.spec_AdvancedDamageSystem.externalPowerConnection = false, nil
    local loads = {extraLoadA = 18}
    target.spec_AdvancedDamageSystem.electricalLabOverrides = loads
    local function verify(join)
        local stream = {}
        if join then
            Charger.onWriteStream(unit, stream, remote)
            Charger.onReadStream(peer, stream, server)
        else
            Charger.onWriteUpdateStream(unit, stream, remote, 4)
            Charger.onReadUpdateStream(peer, stream, 0, server)
        end
        assert(stream.index == #stream)
        local value = ADS_Electrical.getMobileChargerReadout(replica, peer).currentA
        near(value, ADS_Electrical.getMobileChargerReadout(target, unit).currentA, 1e-9, "same reading on both peers")
        return value
    end
    local battery = solve(target, 250, 1)
    local reading = verify(true)
    near(reading, battery.debugData.battery.externalCommonNetA, 0.051, "current includes accessory load")
    assert(reading >= 18)
    local dirty = unit.dirty
    solve(target, 250, 1)
    assert(unit.dirty == dirty, "unchanged readings do not raise another flag")
    loads.extraLoadA = 0
    solve(target, 250, 1)
    assert(unit.dirty > dirty and verify(false) < 4)
    battery.isCranking, replica.spec_AdvancedDamageSystem.isCranking = true, true
    solve(target, 250, 1)
    local limit = Charger.isPortable(unit) and C.BS140_CRANK_CURRENT_A or C.MOBILE_CHARGER_CRANK_CURRENT_A
    local boost = verify(false)
    near(boost, battery.debugData.battery.externalCommonNetA, 0.051, "actual starter load, including partial boost")
    assert(boost > 100 and boost <= limit and Charger.getMeterCurrentA(peer) == boost)
    battery.isCranking, replica.spec_AdvancedDamageSystem.isCranking = false, false
    assert(ADS_Electrical.clearMobileChargerConnection(target, unit))
    assert(verify(false) == 0, "disconnect clears the previous output")
    local quiet = {}
    Charger.onWriteUpdateStream(unit, quiet, remote, 0)
    assert(#quiet == 1 and not quiet[1], "no meter payload on clean updates")
    Cord.onDelete(unit)
    Cord.onDelete(peer)
    C.EQUIPMENT_NEEDS_POWER = true
end
byId[11], byId[12], byId[13] = outletCopy, player, charger
Cord.update(250)
assert(Cord.getOutlet(copy) == outletCopy and outletCopy.adsPowerOutlet.appliance == copy)
local connected = copy[CORD_SPEC].outlet
sync()
assert(copy[CORD_SPEC].outlet == connected)

-- Unplugging works at both ends and stows the cord.
player.rootNode.x = 3.4
assert(not Cord.request(charger, "unplug"))
assert(not Cord.request(charger, "unplug", newOutlet(3, "other")))
assert(not Cord.request(charger, "unplug", outlet), "neither end is within reach")
player.rootNode.x = 4
assert(Cord.request(charger, "unplug", outlet) and outlet.adsPowerOutlet.appliance == nil)
player.rootNode.x = 1
assert(Cord.request(charger, "take"))
player.rootNode.x = 6
assert(Cord.request(charger, "plug", outlet))
sync()
player.rootNode.x = 1
assert(Cord.request(charger, "unplug") and outlet.adsPowerOutlet.appliance == nil)
sync()
assert(Cord.getOutlet(copy) == nil and outletCopy.adsPowerOutlet.appliance == nil and not Cord.getIsOut(copy))

-- The simulated clock can jump between checks. Reading or removing the plug
-- finishes the elapsed interval even if the regular cord update has not run.
do
    local before = meteredKWh()
    gameTimeMs = 3600000
    g_currentMission.missionInfo.timeScale = 1
    spec.chargeAh = 0
    player.rootNode.x = 1
    assert(Cord.request(charger, "take"))
    player.rootNode.x = 6
    assert(Cord.request(charger, "plug", outlet))

    local chargingA = C.MOBILE_CHARGER_MAINS_CURRENT_A
    gameTimeMs = gameTimeMs + 1800000
    Cord.update(1000)
    near(spec.chargeAh, chargingA * 0.5, 1e-9, "the periodic recharge follows the game clock jump")

    gameTimeMs = gameTimeMs + 900000
    local firstRead = meteredKWh()
    near(firstRead - before, chargingA * 0.75 * kwPerAmp, 1e-9, "the meter settles the partial interval")
    assert(meteredKWh() == firstRead, "repeated reads at the same time count once")

    gameTimeMs = gameTimeMs + 360000
    assert(Cord.request(charger, "unplug", outlet))
    near(spec.chargeAh, chargingA * 0.85, 1e-9, "unplugging settles the remaining charge")
    near(meteredKWh() - firstRead, chargingA * 0.1 * kwPerAmp, 1e-9, "the final interval belongs to the old outlet")

    local lastRead = meteredKWh()
    gameTimeMs = gameTimeMs + 3600000
    Cord.update(1000)
    assert(meteredKWh() == lastRead, "the meter stops after unplugging")
    gameTimeMs = nil
end

-- The server takes the player from the connection.
Class = function(class) return {__index = class} end
Event = {new = function(mt) return setmetatable({}, mt) end}
InitEventClass = function() end
dofile("scripts/events/ADS_MobileChargerEvent.lua")
local function deliver(action, target)
    local event, stream = ADS_MobileChargerEvent.emptyNew(), {}
    event.appliance, event.action, event.outlet = charger, action, target
    event:writeStream(stream, server)
    event:readStream(stream, remote)
    assert(stream.index == #stream)
end
byId[11] = outlet
guest.rootNode.x = 1
deliver("take")
assert(Cord.getHeld(guest) == charger)
sync()
guest.rootNode.x = 6
deliver("plug", outlet)
assert(Cord.getOutlet(charger) == outlet)

-- Invalid ends stow the cord: moved charger, removed outlet, walked away, left the game.
charger.components[1].node.children[2].x = -3
Cord.update(250)
assert(Cord.getOutlet(charger) == nil)
charger.components[1].node.children[2].x = 0
local function plugIn(target)
    player.rootNode.x = 1
    assert(Cord.request(charger, "take"))
    player.rootNode.x = 6
    assert(Cord.request(charger, "plug", target or outlet))
end

-- Finish the output interval before changing supply. The vehicle timestamp
-- and the loose battery's hand tool timer each prevent replay at the next tick.
do
    local target = tractor(0.05)
    local targetSpec = target.spec_AdvancedDamageSystem
    target.updateBatteryChargingModel = ADS_Electrical.updateBatteryChargingModel
    targetSpec._electricalSettledUntil = g_currentMission.time
    local lead = {isMobileChargerCables = true, connectedVehicleA = target}
    local tool = {["spec_ADS_TEST.adsHandTools"] = lead}
    charger.spec_handToolHolders = {handToolHolders = {{getSpawnedHandTool = function() return tool end}}}
    g_currentMission.missionInfo.timeScale = 360
    spec.chargeAh = 100

    local before = meteredKWh()
    g_currentMission.time = g_currentMission.time + 1000
    plugIn()
    local outputAh = gained(targetSpec, 0.05) + targetSpec.iLoads / 3600
    assert(outputAh > 0)
    near(spec.chargeAh, 100 - outputAh, 1e-9, "plugging in finishes output from the built-in battery")
    assert(meteredKWh() == before, "the meter starts when the grid takes over")

    local priorSoc = targetSpec.batterySoc
    g_currentMission.time = g_currentMission.time + 1000
    local firstRead = meteredKWh()
    outputAh = gained(targetSpec, priorSoc) + targetSpec.iLoads / 3600
    assert(outputAh > 0)
    near(firstRead - before, outputAh * kwPerAmp, 1e-9, "the reading includes pending vehicle output")
    ADS_Electrical.updateBatteryChargingModel(target, 1000)
    assert(meteredKWh() == firstRead, "the next electrical tick does not replay the settled interval")

    priorSoc = targetSpec.batterySoc
    g_currentMission.time = g_currentMission.time + 1000
    local oldOwner, nextFarm = outlet.getOwnerFarmId, OUTLET_FARM + 1
    outlet.getOwnerFarmId = function() return nextFarm end
    ADS_Electricity.ownerChanged(outlet)
    outputAh = gained(targetSpec, priorSoc) + targetSpec.iLoads / 3600
    assert(outputAh > 0)
    near(meteredKWh() - firstRead, outputAh * kwPerAmp, 1e-9, "an ownership change settles output for the old owner")
    assert(meteredKWh(nextFarm) == 0)

    priorSoc = targetSpec.batterySoc
    g_currentMission.time = g_currentMission.time + 1000
    assert(Cord.request(charger, "unplug", outlet))
    outputAh = gained(targetSpec, priorSoc) + targetSpec.iLoads / 3600
    assert(outputAh > 0)
    near(meteredKWh(nextFarm), outputAh * kwPerAmp, 1e-9, "unplugging finishes grid-fed vehicle output for the new owner")
    outlet.getOwnerFarmId = oldOwner

    targetSpec.externalPowerConnection.object = {}
    local settledAt = targetSpec._electricalSettledUntil
    g_currentMission.time = g_currentMission.time + 1000
    Charger.flushOutput(charger)
    assert(targetSpec._electricalSettledUntil == settledAt, "a stale clamp reference cannot settle a different source")

    ADS_ConsumablePack, loose.soc, lead.connectedVehicleA = pack, 0.1, part
    plugIn()
    before = meteredKWh()
    lead.looseBatteryChargeMs = 500
    assert(Cord.request(charger, "unplug", outlet))
    assert(lead.looseBatteryChargeMs == 0 and loose.soc > 0.1)
    near(meteredKWh() - before, (loose.soc - 0.1) * 100 * kwPerAmp, 1e-9, "unplugging settles the loose battery's pending output")
    Charger.flushOutput(charger)
    assert(lead.looseBatteryChargeMs == 0, "the loose battery interval is consumed once")
    plugIn()
    before = meteredKWh()
    local initial = loose.soc
    pack.setChargerSource = function(_, source) assert(source == nil and lead.looseBatteryChargeMs == 0) end
    lead.looseBatteryChargeMs = 300
    assert(ADS_Electrical.clearMobileChargerConnection(part, charger))
    assert(loose.soc > initial)
    near(meteredKWh() - before, (loose.soc - initial) * 100 * kwPerAmp, 1e-9, "removing the clamps settles pending output")
    assert(Cord.request(charger, "unplug", outlet))
    ADS_ConsumablePack, charger.spec_handToolHolders = nil, nil
end

-- The DG7500 can start and stop between cord checks without moving the plug.
do
    local generator = {isServer = true, rootNode = node(6), getNextDirtyFlag = function() return 1 end,
        getLastSpeed = function() return 0 end, getIsSynchronized = function() return true end}
    local socket = Outlet.mountOnGenerator(generator, 1, generator.rootNode, nil, "")
    Outlet.onFinalizePlacement(socket)
    local before, scale = meteredKWh(), 120
    local oldScale = g_currentMission.missionInfo.timeScale
    g_currentMission.missionInfo.timeScale, gameTimeMs, spec.chargeAh = scale, 0, 50
    plugIn(socket)
    local lead = {isMobileChargerCables = true, connectedVehicleA = part}
    local tool = {["spec_ADS_TEST.adsHandTools"] = lead}
    charger.spec_handToolHolders = {handToolHolders = {{getSpawnedHandTool = function() return tool end}}}
    ADS_ConsumablePack, loose.soc = pack, 0.1

    gameTimeMs, lead.looseBatteryChargeMs = 50 * scale, 50
    Cord.update(50)
    Outlet.setPowered(socket, true)
    local initial = spec.chargeAh
    assert(loose.soc > 0.1 and lead.looseBatteryChargeMs == 0)
    near(50 - initial, (loose.soc - 0.1) * 100, 1e-9, "before startup the clamps draw from the MC-60")
    local perMs = C.MOBILE_CHARGER_MAINS_CURRENT_A * scale / 3600000
    gameTimeMs = 250 * scale
    Cord.update(200)
    near(spec.chargeAh, initial + 200 * perMs, 1e-9, "no recharge during startup")
    local priorSoc = loose.soc
    gameTimeMs, lead.looseBatteryChargeMs = 350 * scale, 300
    Cord.update(100)
    Outlet.setPowered(socket, false)
    assert(loose.soc > priorSoc and lead.looseBatteryChargeMs == 0)
    near(spec.chargeAh, initial + 300 * perMs, 1e-9, "the generator covers both loads through shutdown")
    gameTimeMs = 500 * scale
    Cord.update(150)
    near(spec.chargeAh, initial + 300 * perMs, 1e-9, "no recharge after shutdown")
    assert(meteredKWh() == before and Cord.getOutlet(charger) == socket)
    Outlet.onDelete(socket)
    ADS_ConsumablePack, charger.spec_handToolHolders = nil, nil
    g_currentMission.missionInfo.timeScale, gameTimeMs = oldScale, nil
end

-- Sleep advances the calendar independently of the real-time tool timers.
-- Battery energy belongs to the hours when charge was actually delivered.
dofile("scripts/events/ADS_SettingsSyncEvent.lua")
local applySettings = ADS_SettingsSyncEvent.applyConfigValues
g_server = {}
do
    local HOUR_MS, DAY_MS = 3600000, 86400000
    local tariff = ADS_Config.ELECTRICITY
    local function reading()
        return ADS_Electricity.getReadings()[OUTLET_FARM]
    end
    local before = reading()
    gameTimeMs = DAY_MS + 20.5 * HOUR_MS
    spec.chargeAh = C.MOBILE_CHARGER_BATTERY_AH - 0.25 * C.MOBILE_CHARGER_MAINS_CURRENT_A
    plugIn()
    gameTimeMs = 2 * DAY_MS + 8 * HOUR_MS
    local after = reading()
    assert(spec.chargeAh == C.MOBILE_CHARGER_BATTERY_AH)
    near(after.dayKWh - before.dayKWh, 0.25 * C.MOBILE_CHARGER_MAINS_CURRENT_A * kwPerAmp, 1e-9,
        "the built-in battery fills before the evening boundary")
    near(after.nightKWh - before.nightKWh, 0, 1e-9, "a full charger has no overnight draw")
    assert(Cord.request(charger, "unplug", outlet))

    local lead = {isMobileChargerCables = true}
    local tool = {["spec_ADS_TEST.adsHandTools"] = lead}
    charger.spec_handToolHolders = {handToolHolders = {{getSpawnedHandTool = function() return tool end}}}
    local connectedSource
    pack.getChargerSource = function() return connectedSource end
    pack.setChargerSource = function(_, source) connectedSource = source end
    ADS_ConsumablePack, loose.soc = pack, 0.99
    before = reading()
    gameTimeMs = 2 * DAY_MS + 20.75 * HOUR_MS
    plugIn()
    assert(ADS_Electrical.establishMobileChargerConnection(part, charger))
    lead.connectedVehicleA = part
    local initialCurrent = ADS_Electrical.getMobileChargerOutputA(part, charger)
    gameTimeMs = 3 * DAY_MS + 8 * HOUR_MS
    after = reading()
    assert(loose.soc == 1 and lead.looseBatteryChargeMs == 0)
    local day = 0.25 * initialCurrent * kwPerAmp
    local night = (1 - 0.25 * initialCurrent) * kwPerAmp
    near(after.dayKWh - before.dayKWh, day, 1e-9, "loose battery receives only 15 minutes of day energy")
    near(after.nightKWh - before.nightKWh, night, 1e-9, "loose battery fills before the next day tariff")
    near(after.cost - before.cost, day * tariff.DAY_PRICE + night * tariff.NIGHT_PRICE, 1e-9,
        "loose battery energy uses both prices")
    assert(ADS_Electrical.clearMobileChargerConnection(part, charger))
    lead.connectedVehicleA = nil
    assert(Cord.request(charger, "unplug", outlet))

    -- The battery fills before an 8 kW load takes over the whole generator.
    -- Spreading its charge across the entire sleep would bill part to the grid.
    local generator = {liters = 100, order = 1}
    local unit = {isServer = true, adsWasteOilGenerator = generator, getOwnerFarmId = function() return OUTLET_FARM end}
    assert(ADS_Electricity.connect(unit))
    ADS_Electricity.setGeneratorRunning(unit, generator, true)
    before = reading()
    loose.soc = 0.99
    plugIn()
    assert(ADS_Electrical.establishMobileChargerConnection(part, charger))
    lead.connectedVehicleA = part
    gameTimeMs = gameTimeMs + 4 * HOUR_MS
    ADS_Electricity.addEnergy(unit, 16, gameTimeMs - 2 * HOUR_MS, gameTimeMs)
    after = reading()
    assert(loose.soc == 1)
    near(after.kWh, before.kWh, 1e-9, "no overlap between charging and the later full load")
    near(after.generatedKWh - before.generatedKWh, 16 + kwPerAmp, 1e-9, "all charge is generated")
    assert(ADS_Electrical.clearMobileChargerConnection(part, charger))
    lead.connectedVehicleA = nil
    assert(Cord.request(charger, "unplug", outlet))
    ADS_Electricity.setGeneratorRunning(unit, generator, false)
    ADS_Electricity.disconnect(unit)

    ADS_ConsumablePack = nil
    local initialSoc = 0.999
    local target = tractor(initialSoc)
    local targetSpec = target.spec_AdvancedDamageSystem
    targetSpec.externalPowerConnection = nil
    target.updateBatteryChargingModel = ADS_Electrical.updateBatteryChargingModel
    before = reading()
    gameTimeMs = 3 * DAY_MS + 20.75 * HOUR_MS
    plugIn()
    assert(ADS_Electrical.establishMobileChargerConnection(target, charger))
    lead.connectedVehicleA = target
    gameTimeMs = 4 * DAY_MS + 8 * HOUR_MS
    g_currentMission.time = g_currentMission.time + 1000
    after = reading()
    assert(targetSpec.batterySoc == 1)
    local supportKWh = targetSpec.iLoads / 3600 * kwPerAmp
    local dayFraction = 1.25 / 11.25
    local batteryKWh = (1 - initialSoc) * targetSpec.debugData.battery.capacityEffectiveAh * kwPerAmp
    near(after.dayKWh - before.dayKWh, batteryKWh + supportKWh * dayFraction, 1e-9,
        "the installed battery fills at the day tariff and bus demand continues")
    near(after.nightKWh - before.nightKWh, supportKWh * (1 - dayFraction), 1e-9,
        "only bus demand remains after the evening boundary")
    assert(reading().kWh == after.kWh)
    assert(ADS_Electrical.clearMobileChargerConnection(target, charger))
    lead.connectedVehicleA = nil
    assert(Cord.request(charger, "unplug", outlet))

    -- A capacity edit immediately after sleep must settle the battery at its
    -- old size even when no player looked at the meter during the interval.
    initialSoc = 0.98
    target = tractor(initialSoc)
    targetSpec = target.spec_AdvancedDamageSystem
    targetSpec.externalPowerConnection = nil
    target.updateBatteryChargingModel = ADS_Electrical.updateBatteryChargingModel
    before = reading()
    plugIn()
    assert(ADS_Electrical.establishMobileChargerConnection(target, charger))
    lead.connectedVehicleA = target
    gameTimeMs = gameTimeMs + 4 * HOUR_MS
    g_currentMission.time = g_currentMission.time + 1000
    local oldFactor = C.BATTERY_USABLE_CAPACITY_FACTOR
    assert(applySettings({batteryUsableCapacityFactor = oldFactor * 2}))
    assert(targetSpec.batterySoc == 1, "the pending interval finishes at the settings edge")
    local oldCapacity = targetSpec.debugData.battery.capacityEffectiveAh
    ADS_Electrical.rescaleBatteryChargeFromSoc(target)
    near(targetSpec.batteryChargeAh, 2 * oldCapacity, 1e-9, "resizing preserves the settled state of charge")
    near(reading().kWh - before.kWh, ((1 - initialSoc) * oldCapacity + targetSpec.iLoads / 3600) * kwPerAmp,
        1e-9, "only the old battery's missing charge belongs on the bill")
    assert(ADS_Electrical.clearMobileChargerConnection(target, charger))
    lead.connectedVehicleA = nil
    assert(Cord.request(charger, "unplug", outlet))
    assert(applySettings({batteryUsableCapacityFactor = oldFactor}))
    charger.spec_handToolHolders, gameTimeMs = nil, nil
end

-- Moving a service truck or closing its bay interrupts power without unplugging.
do
    local daily = newOutlet(6, "daily")
    daily.adsPowerOutlet.mobile = daily
    daily.getLastSpeed = function(self) return self.speed or 0 end
    daily.adsGetIsDailyServiceBayOpen = function(self) return not self.closed end
    player.rootNode.x = 1
    assert(Cord.request(charger, "take"))
    player.rootNode.x = 5
    gameTimeMs, spec.chargeAh = 0, 0
    assert(Cord.request(charger, "plug", daily))
    local dirty = charger.dirty

    daily.adsPowerOutlet.node.x, daily.speed = 7, 5
    gameTimeMs = 900000
    Cord.update(250)
    assert(Cord.getOutlet(charger) == daily and Cord.getPoweredOutlet(charger) == nil)
    assert(charger.dirty == dirty and spec.chargeAh == 0)

    daily.speed, daily.closed = 0, true
    gameTimeMs = 1800000
    Cord.update(250)
    assert(Cord.getOutlet(charger) == daily and Cord.getPoweredOutlet(charger) == nil)
    assert(charger.dirty == dirty and spec.chargeAh == 0)

    daily.closed = false
    gameTimeMs = 2700000
    Cord.update(250)
    assert(Cord.getPoweredOutlet(charger) == daily and spec.chargeAh == 0)
    gameTimeMs = 3600000
    Cord.update(250)
    near(spec.chargeAh, C.MOBILE_CHARGER_MAINS_CURRENT_A * 0.25, 1e-9, "charging resumes with restored power")

    daily.adsPowerOutlet.node.x, daily.speed = 8.01, 5
    Cord.update(250)
    assert(Cord.getOutlet(charger) == nil and Outlet.isFree(daily))
    Outlet.onDelete(daily)
    gameTimeMs = nil
end

local doomed = newOutlet(6, "doomed")
plugIn(doomed)
Outlet.onDelete(doomed)
assert(Cord.getOutlet(charger) == nil and not Cord.getIsOut(charger))
player.rootNode.x = 1
assert(Cord.request(charger, "take"))
player.rootNode.x = 8.5
Cord.update(250)
assert(held() == nil, "the cord is 8 m long")
player.rootNode.x = 1
assert(Cord.request(charger, "take"))
player.left = true
Cord.update(250)
assert(held() == nil)
player.left = nil

-- Switching the power setting off stows the cord, so nothing recharges meanwhile.
plugIn()
spec.chargeAh = 10
assert(applySettings({equipmentNeedsPower = false}))
assert(Cord.getOutlet(charger) == nil and outlet.adsPowerOutlet.appliance == nil, "setting stows the cord immediately")
Cord.update(1000)
assert(Cord.getOutlet(charger) == nil and outlet.adsPowerOutlet.appliance == nil and spec.chargeAh == 10)
assert(applySettings({equipmentNeedsPower = true}))
assert(Charger.getAvailableAh(charger) == 10)

-- The air compressor uses the same cord and has no battery.
local compressor = newCharger(0, false, true)
assert(not Cord.getIsPowered(compressor), "no outlet, no air")
C.EQUIPMENT_NEEDS_POWER = false
assert(Cord.getIsPowered(compressor))
C.EQUIPMENT_NEEDS_POWER = true
player.rootNode.x = 1
assert(Cord.request(compressor, "take") and not Cord.getIsPowered(compressor))
assert(not Cord.request(charger, "take"), "one plug per player")
player.rootNode.x = 6
assert(Cord.request(compressor, "plug", outlet) and Cord.getIsPowered(compressor))
Cord.update(1000)
assert(Cord.getOutlet(compressor) == outlet, "stays connected")
assert(Cord.getCanBePickedUp(compressor, function() return true end))
assert(Cord.getIsEnterable(compressor, function() return true end))
local compressorCord = compressor[CORD_SPEC].cordOutlet
compressorCord.x = -2
Cord.update(250)
assert(Cord.getOutlet(compressor) == outlet and Cord.getIsPowered(compressor), "the full 8 m is usable")
compressorCord.x = -2.01
Cord.update(250)
assert(Outlet.isFree(outlet) and not Cord.getIsPowered(compressor), "over 8 m disconnects from a fixed outlet")
compressorCord.x = 0
player.rootNode.x = 1
assert(Cord.request(compressor, "take"))
player.rootNode.x = 6
assert(Cord.request(compressor, "plug", outlet))
assert(Cord.request(compressor, "unplug", outlet) and not Cord.getIsPowered(compressor))
assert(Cord.getIsPowered({}) and Cord.getIsPowered(nil), "anything without the cord needs no outlet")
Cord.onDelete(compressor)

-- ----------------------------------------------------------
--                    SAVEGAME
-- ----------------------------------------------------------
local xml = {values = {}, setValue = function(self, key, value) self.values[key] = value end,
    getValue = function(self, key, default) if self.values[key] == nil then return default end return self.values[key] end}
local key = "vehicles.vehicle(0)"
plugIn()
spec.chargeAh = 25
Cord.saveToXMLFile(charger, xml, key .. ".ADS_TEST.adsMainsCord")
Charger.saveToXMLFile(charger, xml, key .. ".ADS_TEST.adsMobileCharger")
Cord.onDelete(charger)
Charger.onDelete(charger)
assert(outlet.adsPowerOutlet.appliance == nil and not Cord.appliances[charger])
local loaded = newCharger(0)
Outlet.outlets[outletCopy] = nil
g_currentMission.isMissionStarted = false
Cord.onPostLoad(loaded, {xmlFile = xml, key = key})
Charger.onPostLoad(loaded, {xmlFile = xml, key = key})
near(loaded[SPEC].chargeAh, 25, 1e-9, "charge is restored")
Cord.update(250)
assert(Cord.getOutlet(loaded) == nil, "the other end may not be loaded yet")
g_currentMission.isMissionStarted = true
g_currentMission.missionInfo.timeScale = 1
Cord.update(250)
assert(Cord.getOutlet(loaded) == outlet, "the plug is still in its outlet")
assert(applySettings({equipmentNeedsPower = false}))
local dirtyBeforeRestore = loaded.dirty
Cord.onPostLoad(loaded, {xmlFile = xml, key = key})
Cord.update(250)
assert(loaded.dirty == dirtyBeforeRestore and Cord.getOutlet(loaded) == nil,
    "a saved plug cannot occupy the socket or send a transient connection while outlets are disabled")
assert(applySettings({equipmentNeedsPower = true}))
Cord.update(250)
assert(Cord.getOutlet(loaded) == nil, "a skipped saved connection stays stowed")
local old = newCharger(0)
Charger.onPostLoad(old, {xmlFile = {getValue = function(_, _, default) return default end}, key = key})
assert(old[SPEC].chargeAh == 100, "older saves start with a full charger")

-- A portable charger has no charge to save, replicate or refill. The same
-- outlet feeds either voltage and meters only the attached consumer.
do
    local bs = newCharger(0, false, false, "ADS_TEST.adsPortableCharger")
    local grid = newOutlet(2, "bs140-test")
    local target = tractor(0.05, false, bs)
    local hand = {["spec_ADS_TEST.adsHandTools"] = {isMobileChargerCables = true}}
    local leads = hand["spec_ADS_TEST.adsHandTools"]
    bs.spec_handToolHolders = {handToolHolders = {{getSpawnedHandTool = function() return hand end}}}
    assert(Charger.isPortable(bs) and bs[SPEC].chargeAh == nil and bs[SPEC].dirtyFlag ~= nil)
    Charger.onPostLoad(bs, {})
    Charger.saveToXMLFile(bs, {}, key)
    local idle = {}
    Charger.onWriteStream(bs, idle, remote)
    assert(#idle == 1 and not idle[1], "idle BS 140 sends only the zero current flag, no battery")
    assert(Charger.getAvailableAh(bs) == 0 and not ADS_Electrical.hasExternalStartPower(target))
    Cord.setEnds(bs, nil, grid)
    assert(Charger.getAvailableAh(bs) == math.huge and ADS_Electrical.hasExternalStartPower(target))
    assert(Charger.getMainsLoadKW(bs) == 0)
    Charger.rechargeServer(bs, 1)
    assert(bs[SPEC].chargeAh == nil)
    leads.connectedVehicleA = target
    local previousCatalog = ADS_VehicleProfile.getCatalogValue
    local voltage = 12
    ADS_VehicleProfile.getCatalogValue = function(_, path)
        if path == "electrical.nominalVoltage" then return voltage end
    end
    local load = Charger.getMainsLoadKW(bs)
    assert(load > 0 and load <= C.BS140_CHARGE_CURRENT_A * kwPerAmp)
    voltage = 24
    near(Charger.getMainsLoadKW(bs), 2 * load, 1e-8, "automatic 24 V generator demand")
    local start = meteredKWh()
    Charger.consumeServer(bs, 1, nil, nil, target)
    near(meteredKWh() - start, 2 * kwPerAmp, 1e-8, "24 V grid consumption")
    ADS_VehicleProfile.getCatalogValue = previousCatalog
    leads.connectedVehicleA = nil
    Cord.setEnds(bs, nil, nil)
    assert(Charger.getAvailableAh(bs) == 0 and not ADS_Electrical.hasExternalStartPower(target))
    C.EQUIPMENT_NEEDS_POWER = false
    assert(Charger.getAvailableAh(bs) == math.huge and ADS_Electrical.hasExternalStartPower(target))
    C.EQUIPMENT_NEEDS_POWER = true
    assert(Charger.getAvailableAh(bs) == 0 and bs[SPEC].chargeAh == nil)
    Cord.onDelete(bs)
end

-- ----------------------------------------------------------
--                    PLUG IN THE HAND
-- ----------------------------------------------------------
-- Moved every frame by the central update, which runs after the player: from the
-- vehicle's own update it trails the camera by a frame and shakes.
g_dedicatedServer = nil
g_currentMission.missionInfo.timeScale = 1
local world, hand, cables, placed = node(0, "world"), node(0), 0, nil
local model = node(0, "powerPlug", {node(0, "cableAttach")})
getRootNode = function() return world end
getParent = function() return charger.rootNode end
link = function(parent, child) child.parent = parent end
delete = function(n) n.deleted = true end
getWorldRotation = function() return 0, 0, 0 end
setWorldRotation = function() end
setWorldTranslation = function(n, x) assert(n == model) placed = x end
g_i3DManager = {loadSharedI3DFile = function() return node(0, "root", {model}), 1 end, releaseSharedI3DFile = function() end}
ADS_Cables = {KIND = {ROPE = 1}, createCable = function() cables = cables + 1 return {} end, deleteCable = function() cables = cables - 1 end}
ADS_PowerOutletView = {getHandPose = function(person) assert(person == player) return hand.x, 1, 0, hand end}
local seen = newCharger(0)
seen.isClient = true
player.rootNode.x, player.tool, player.driving, player.carrying = 0, nil, false, false
assert(Cord.requestServer(seen, player, "take") and Cord.onUpdate == nil)
assert(model.parent == world and placed == 0 and cables == 1, "the plug hangs in world space, not on the physics body")
for _, x in ipairs({0.1, 0.2}) do
    hand.x = x
    Cord.update(1)
    assert(placed == x, "the plug is at the hand in every frame, not only on the timer")
end
Cord.onDelete(seen)
assert(model.deleted and cables == 0)

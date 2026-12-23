-- The Daily preserves native engine fuel while using the shared service station.
g_currentModName, g_currentModDirectory = "ADS_TEST", ""
dofile("scripts/ADS_Config.lua")
dofile("scripts/items/ADS_FieldServiceSkid.lua")
dofile("scripts/items/ADS_VehicleToolBox.lua")
dofile("scripts/items/ADS_BarrelPallet.lua")
local Station = ADS_FieldServiceSkid
local specKey = "spec_ADS_TEST.adsFieldServiceSkid"
local handSpecKey = "spec_ADS_TEST.adsHandTools"

assert(ADS_Config.FIELD_SERVICE_SKID.TRUCK_STORAGE_SLOTS == 24)
ADS_Utils = {isHeadlessServer = function() return false end}
FillType = {UNKNOWN = 0, DIESEL = 1, RED_DIESEL = 2}
ToolType = {UNDEFINED = 0}
MathUtil = {
    vector2Length = function(x, y) return math.sqrt(x * x + y * y) end,
    vector3Length = function(x, y, z) return math.sqrt(x * x + y * y + z * z) end,
}
local nodes = {
    truck = {0, 0, 0}, dailyRearPlane = {0, 0, -2.25}, engineFuel = {1, 0, 1},
    serviceFuel = {-1, 0, -2}, barrel = {0, 0, -5},
    skidLockerInteractionLeft = {-1, 0, 0}, skidLockerInteractionRight = {1, 0, 0},
    skidLightSwitch = {1, 0, -1}, skidCraneSwitch = {1, 0, -2}, skidFillMotorOil = {0, 0, -3},
    oilDock = {0, 0, -2}, airDock = {1, 0, -1}, cableDock = {-1, 0, -1},
    wasteOilDock = {0, 0, -2}, wasteCoolantDock = {0, 0, -2}
}
I3DUtil = {indexToObject = function(_, mapping) return mapping end}
local playerPosition = {0, 0, -2.5}
function getWorldTranslation(node)
    if node == "player" then return unpack(playerPosition) end
    return unpack(nodes[node])
end
function worldToLocal(node, x, y, z)
    local nx, ny, nz = getWorldTranslation(node)
    return x - nx, y - ny, z - nz
end
local visibility = {}
function setVisibility(node, value) visibility[node] = value end
g_i18n = {getText = function(_, key) return key end}

local player = {
    rootNode = "player",
    getIsInVehicle = function(self) return self.driving ~= nil end,
    getCurrentVehicle = function(self) return self.driving end,
    getAreHandsHoldingObject = function() return false end,
    getHeldHandTool = function(self) return self.tool end,
    getCanPickupHandTool = function() return true end,
    setCurrentHandTool = function(self, tool) self.tool = tool end,
}
g_localPlayer = player
g_currentMission = {accessHandler = {canPlayerAccess = function() return true end}}

local fillTypes = {1, 10, 11, 12, 13, 1, 14, 15}
local levels = {7, 0, 10, 20, 30, 1, 2, 3}
local supported = {{[1] = true}, {[10] = true}, {[11] = true}, {[12] = true}, {[13] = true},
    {[1] = true}, {[14] = true}, {[15] = true}}
local bays = {}
local craneProgress
local truck = {
    [specKey] = {}, isServer = true, isClient = true, rootNode = "truck", i3dMappings = {dailyServiceStation = 1},
    spec_handToolHolders = {handToolHolders = {}},
    adsGetIsDailyServiceBayOpen = function(_, bay) return bays[bay] == true end,
    adsApplyDailyServiceCraneProgress = function(_, progress) craneProgress = progress end,
    getNextDirtyFlag = function() return 1 end,
    raiseDirtyFlags = function() end,
    raiseActive = function() end,
    getOwnerFarmId = function() return 1 end,
    getLastSpeed = function() return 0 end,
    getFillUnits = function() return levels end,
    getFillUnitFillType = function(_, index) return fillTypes[index] end,
    getFillUnitFillLevel = function(_, index) return levels[index] end,
    getFillUnitSupportedFillTypes = function(_, index) return supported[index] end,
    getFillUnitSupportsFillType = function(_, index, fillType) return supported[index][fillType] == true end,
    getFillUnitFreeCapacity = function(_, index) return 60 - levels[index] end,
    getFillUnitExactFillRootNode = function(_, index)
        if index == 1 then return "engineFuel" end
        if index == 6 then return "serviceFuel" end
    end,
    getConsumerFillUnitIndex = function(_, fillType) if fillType == FillType.DIESEL then return 1 end end,
    addFillUnitFillLevel = function(_, _, index, liters)
        levels[index] = levels[index] + liters
        return liters
    end,
}
local function newTool(holderType, node)
    local holder = {
        parent = truck, holderType = holderType, holderNode = node,
        activatable = {takeText = "Take %s", storeText = "Return %s"},
        setStoreCallback = function(self, callback) self.storeCallback = callback end,
        setPickupCallback = function(self, callback) self.pickupCallback = callback end,
    }
    local tool = {typeDesc = holderType, spec_tethered = {attachedHolder = holder}, [handSpecKey] = {}}
    holder.stowed = tool
    function holder:getHandTool() return self.stowed end
    function holder:getSpawnedHandTool() return tool end
    function holder:getCanPickupHandTool() return self.stowed == nil end
    function tool:getCarryingPlayer() return holder.stowed == nil and player or nil end
    function tool:setHolder(target)
        if target == holder then
            holder.stowed, player.tool = self, nil
            holder.storeCallback(self)
        else
            holder.stowed = nil
            holder.pickupCallback(self)
        end
    end
    table.insert(truck.spec_handToolHolders.handToolHolders, holder)
    return tool
end
local oil = newTool("ADSSKIDGUN_MOTOROIL", "oilDock")
local utto = newTool("ADSSKIDGUN_UTTO", "uttoDock")
local hydraulic = newTool("ADSSKIDGUN_HYDRAULIC", "hydraulicDock")
local coolant = newTool("ADSSKIDGUN_COOLANT", "coolantDock")
local diesel = newTool("ADSSKIDGUN_DIESEL", "dieselDock")
local air = newTool("ADSAIRGUN", "airDock")
local charger = newTool("ADSCHARGERCABLES", "cableDock")
local wasteOil = newTool("ADSSKIDWASTE_OIL", "wasteOilDock")
local wasteCoolant = newTool("ADSSKIDWASTE_COOLANT", "wasteCoolantDock")

local nativeRefills, filtered = 0, false
Motorized = {onFillUnitFillLevelChanged = function(vehicle, index, delta, fillType)
    assert(vehicle == truck and index == 1 and delta == 15 and fillType == FillType.DIESEL)
    nativeRefills = nativeRefills + 1
end}
SpecializationUtil = {removeEventListener = function(vehicle, name, spec)
    assert(vehicle == truck and name == "onFillUnitFillLevelChanged" and spec == Motorized)
    filtered = true
end}
Station.onLoad(truck)
assert(filtered)
Station.onFillUnitFillLevelChanged(truck, 6, 15, FillType.DIESEL)
Station.onFillUnitFillLevelChanged(truck, 1, -1, FillType.DIESEL)
assert(nativeRefills == 0)
Station.onFillUnitFillLevelChanged(truck, 1, 15, FillType.DIESEL)
assert(nativeRefills == 1)
ADS_MobileServiceWorkshop.onRegistered(truck)
ADS_ServiceFluids.onRegistered(truck)
assert(Station.isDailyServiceStation(truck) and Station.isWorkshopActive(truck) and craneProgress == 0)
local tank, node = Station.getDieselTank(truck)
assert(tank == 1 and node == "engineFuel" and truck[specKey].fuelFillUnitIndex == 6)
assert(not supported[1][FillType.RED_DIESEL] and supported[6][FillType.RED_DIESEL])
local function nativeAllowsFuel() return true end
assert(Station.getFillUnitAllowsFillType(truck, nativeAllowsFuel, 1, FillType.RED_DIESEL))
assert(not Station.getFillUnitAllowsFillType(truck, nativeAllowsFuel, 6, FillType.RED_DIESEL))
levels[6] = 0
assert(Station.getFillUnitAllowsFillType(truck, nativeAllowsFuel, 6, FillType.RED_DIESEL))
assert(Station.getMaterialLiters(truck) == 60, "material balance includes only the four fresh service units")
local _, _, oilTank, _, stowedHose = Station.getToolSupply(oil)
assert(oilTank == 2 and stowedHose == nil)
for index, gun in ipairs({oil, utto, hydraulic, coolant, diesel}) do
    local source, outlet, slot, isFuel = Station.getToolSupply(gun)
    assert(source == truck and outlet ~= nil and slot == index + 1 and (isFuel == true) == (index == 5))
end
assert(select(3, Station.getWasteToolSupply(wasteOil)) == 7)
assert(select(3, Station.getWasteToolSupply(wasteCoolant)) == 8)

assert(visibility.oilDock == false and visibility.dailyParked1 == true and visibility.dailyParked6 == true)
assert(not Station.transferHolderTool(truck, player, 1, true))
bays[5] = true
playerPosition = {0.5, 0, -2}
assert(not Station.transferHolderTool(truck, player, 1, true), "standing beside the rear bay is not rear access")
playerPosition = {0, 0, -2.5}
assert(Station.transferHolderTool(truck, player, 1, true))
assert(player.tool == oil and visibility.dailyParked1 == false and visibility.dailyParked6 == true)
assert(not Station.canCloseServiceBay(truck, 5) and Station.canCloseServiceBay(truck, 1))
assert(Station.canUseToolSupply(oil, player) and not Station.canUseToolSupply(air, player))
assert(Station.transferHolderTool(truck, player, 1, false))
assert(visibility.dailyParked1 == true and Station.canCloseServiceBay(truck, 5))
truck.adsPowerOutlet = {holder = player}
assert(not Station.canCloseServiceBay(truck, 2) and Station.canCloseServiceBay(truck, 5))
truck.adsPowerOutlet = {vehicle = {}}
assert(not Station.canCloseServiceBay(truck, 2))
truck.adsPowerOutlet = {}
assert(Station.canCloseServiceBay(truck, 2))
charger[handSpecKey].connectedVehicleA = {}
assert(not Station.canCloseServiceBay(truck, 2), "parked chassis leads keep their shutter open")

playerPosition = {1.5, 0, 0}
assert(Station.getStorageDisplayMarker(truck, player) == nil)
bays[3], bays[4] = true, true
local first, count = ADS_VehicleToolBox.getSlotRange(truck, player)
assert(first == 13 and count == 12)
assert(Station.getStorageDisplayMarker(truck, player) == "skidLockerInteractionRight")
playerPosition = {-1.5, 0, 0}
first, count = ADS_VehicleToolBox.getSlotRange(truck, player)
assert(first == 1 and count == 12)
bays[4] = false
assert(Station.getStorageDisplayMarker(truck, player) == nil, "the opposite locker has no marker through the truck")
assert(not Station.setCraneServer(truck, player, true))
playerPosition = {1.5, 0, -2}
-- A motorized workshop loads two banks of sounds on the same owner.
dofile("scripts/core/ADS_Audio.lua")
local on, off, motor, repair = {}, {}, {}, {}
local played = {}
g_soundManager = {playSample = function(_, sample) played[#played + 1] = sample end}
truck.spec_AdvancedDamageSystem = {samples = {repairBackground = repair}}
truck.adsAudio = {samples = {
    fieldServiceSkidSwitchOn = on, fieldServiceSkidSwitchOff = off, airCompressorMotorTool = motor,
}}
assert(Station.setWorkLightsServer(truck, player, true))
assert(Station.setWorkLightsServer(truck, player, true))
assert(visibility.skidWorkLights and not visibility.skidRearLightOff and not visibility.skidSideLightsOff)
assert(Station.setWorkLightsServer(truck, player, false))
assert(not visibility.skidWorkLights and visibility.skidRearLightOff and visibility.skidSideLightsOff)
assert(Station.setCraneServer(truck, player, true))
assert(Station.setCraneServer(truck, player, true))
assert(Station.setCraneServer(truck, player, false))
assert(Station.setCraneServer(truck, player, true))
assert(#played == 5 and played[1] == on and played[2] == off and played[3] == on and played[4] == off and played[5] == on)
ADS_MobileCharger = {updateStationCables = function() end}
Station.onUpdate(truck, ADS_Config.FIELD_SERVICE_SKID.CRANE_DURATION_MS)
assert(craneProgress == 1 and Station.isWorkshopCraneReady(truck))

truck.lastSpeedReal = 0.001
Station.onUpdate(truck, ADS_Config.FIELD_SERVICE_SKID.CRANE_DURATION_MS)
assert(craneProgress == 0 and not Station.isWorkshopCraneReady(truck))
assert(#played == 5, "automatic stowing is silent")
assert(ADS_Audio.updateLoop(truck, "tool.airCompressor.motor", {loops = 0}))
assert(ADS_Audio.updateLoop(truck, "tool.airCompressor.motor", {loops = 0}))
assert(ADS_Audio.play(truck, "vehicle.repair.background"))
assert(#played == 7 and played[6] == motor and played[7] == repair)
truck.lastSpeedReal = 0
local drive, stops = {}, 0
truck.adsAudio.samples.fieldServiceCraneDrive = drive
g_soundManager.stopSample = function(_, sample) assert(sample == drive) stops = stops + 1 end
assert(Station.setCraneServer(truck, player, true))
local quarter = ADS_Config.FIELD_SERVICE_SKID.CRANE_DURATION_MS / 4
for i = 1, 3 do Station.onUpdate(truck, quarter) end
assert(played[9] == drive and #played == 9 and stops == 0)
Station.onUpdate(truck, quarter)
assert(stops == 1)
assert(Station.isWorkshopCraneReady(truck))
assert(Station.setCraneServer(truck, player, false))
assert(not Station.isWorkshopCraneReady(truck), "manual folding withdraws the crane immediately")
for i = 1, 4 do Station.onUpdate(truck, quarter) end
assert(played[11] == drive and #played == 11 and stops == 2)

local barrelLiters = 5
local barrelSpec = "spec_ADS_TEST.adsBarrelPallet"
local pallet = {
    [barrelSpec] = {drums = {{present = true}}}, rootNode = "barrel",
    getFillUnitFillLevel = function() return barrelLiters end,
    getOwnerFarmId = function() return 1 end,
    getFillUnitFillType = function() return 10 end,
    addFillUnitFillLevel = function(_, _, index, liters)
        assert(index == 1)
        barrelLiters = barrelLiters + liters
        return liters
    end,
}
ADS_OilBarrels = {PALLET_SPEC = barrelSpec}
ADS_ServiceMaterial = {transferCost = function(source, target, added, available)
    assert(source == pallet and target == truck and added == 5 and available == 5)
end}
bays[5] = false
player.driving = truck
assert(Station.fillFromBarrel(truck, player, 1, pallet) == 0, "a cab request cannot fill the engine from a barrel")
assert(Station.fillFromBarrel(truck, player, 2, pallet) == 5)
assert(levels[1] == 7 and levels[2] == 5 and barrelLiters == 0)
assert(Station.getAllowLoadTriggerActivation(truck, function() return true end, truck))
assert(not Station.getAllowLoadTriggerActivation(truck, function() return false end, truck))

-- Save again before pending items resolve, then reload. Old right-hand tools
-- must not move to the left bank or be remapped twice.
g_server = {}
local function roundTrip(slots)
    local data, file = {}, {}
    local key = "vehicle.ADS_TEST.adsFieldServiceSkid"
    local prefix = key .. ".toolBox.item("
    for i, slot in ipairs(slots) do
        local item = prefix .. (i - 1) .. ")"
        data[item .. "#slot"], data[item .. "#uniqueId"] = slot, tostring(slot)
    end
    function file:hasProperty(k) return data[k .. "#slot"] ~= nil end
    function file:getValue(k, fallback) return data[k] or fallback end
    function file:setValue(k, v) data[k] = v end
    local result
    for pass = 1, 2 do
        Station.onPostLoad(truck, {key = "vehicle", xmlFile = file})
        data = {}
        Station.saveToXMLFile(truck, file, key)
        assert(data[key .. "#lockerSlotsPerSide"] == 12)
        result = {}
        local seen = {}
        for i = 1, #slots do
            local item = prefix .. (i - 1) .. ")"
            local slot = data[item .. "#slot"]
            assert(slot and not seen[slot])
            seen[slot] = true
            result[tonumber(data[item .. "#uniqueId"])] = slot
        end
    end
    return result
end
local sparse = roundTrip({1, 14, 17, 28, 31})
assert(sparse[1] == 1 and sparse[14] == 2 and sparse[17] == 13 and sparse[28] == 24 and sparse[31] == 14)
local full = {}
for i = 1, 32 do full[i] = i end
local mapped = roundTrip(full)
assert(mapped[12] == 12 and mapped[13] == 25 and mapped[17] == 13 and mapped[32] == 32)
local items, drops = {}, {}
for i = 1, 32 do items[i] = {uniqueId = tostring(i), stored = true} end
g_currentMission.vehicleSystem = {vehicles = items}
ADS_Canisters = {
    CANISTER_CAPACITY_LITERS = 5,
    getCanisterFluid = function() return 11, 5, 5 end,
    isStored = function(item) return item.stored end,
    unparkStoredServer = function(item, _, _, z)
        assert(math.abs(z) < 2 and not drops[z])
        drops[z], item.stored = true, false
        return true
    end,
}
ADS_Utils.getDropPositionBesideVehicle = function(_, offset) return 0, 0, offset end
function getWorldRotation() return 0, 0, 0 end
NetworkUtil = {getObjectId = function(item) return tonumber(item.uniqueId) end}
ADS_VehicleToolBox.update(16)
local slotCount, ids = ADS_VehicleToolBox.getNetworkState(truck)
assert(slotCount == 24)
for i, item in ipairs(items) do
    assert(item.stored == (mapped[i] <= 24))
    if item.stored then assert(ids[mapped[i]] == i) end
end

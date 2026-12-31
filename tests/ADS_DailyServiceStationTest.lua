-- The Daily preserves native engine fuel while using the shared service station.
g_currentModName, g_currentModDirectory = "ADS_TEST", ""
dofile("scripts/ADS_Config.lua")
dofile("scripts/items/ADS_FieldServiceSkid.lua")
dofile("scripts/items/ADS_MobileCharger.lua")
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
    skidLockerInteractionLeft = {-1.055, 1.77, -4.06}, skidLockerInteractionRight = {-1.055, 1.77, -3.04},
    dailyLockerMarkerA = {-1.055, 1.945, -4.06}, dailyLockerMarkerB = {-1.055, 1.945, -3.04},
    skidLightSwitch = {1, 0, -1}, skidCraneSwitch = {1, 0, -2}, skidFillMotorOil = {0, 0, -3},
    oilDock = {0, 0, -2}, airDock = {1, 0, -1}, cableDock = {-1, 0, -1},
    uttoDock = {0, 0, -2}, hydraulicDock = {0, 0, -2}, coolantDock = {0, 0, -2}, dieselDock = {0, 0, -2},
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
        getSpawnsHandTool = function() return true end,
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
            if holder.storeCallback ~= nil then holder.storeCallback(self) end
        else
            holder.stowed = nil
            if holder.pickupCallback ~= nil then holder.pickupCallback(self) end
        end
        ADS_MobileCharger.onHolderChanged(holder)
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
local deleted = {}
ADS_Cables = {
    KIND = {ROPE = "rope"},
    getVehicleClipPoint = function() end,
    createCable = function(rope) return rope end,
    deleteCable = function(rope) deleted[rope] = true end,
}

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
local chargerSpec = charger[handSpecKey]
chargerSpec.pendingJumperVehicleAId = 42
ADS_ServiceFluids.onRegistered(truck)
local chargerHolder, chargerLeads = Station.getChargerMount(truck)
assert(visibility.dailyParked7 == false and visibility.cableDock == false,
    "joining with a pending target hides both parked meshes at registration")
assert(chargerLeads.cables == nil)
chargerSpec.connectedVehicleA = {}
chargerSpec.pendingJumperVehicleAId = nil
ADS_MobileCharger.updateStationCables(truck)
assert(visibility.dailyParked7 == false and chargerLeads.cables.ropes.pos and chargerLeads.cables.ropes.neg,
    "resolving the joined connection shows only the deployed leads")
chargerSpec.connectedVehicleA = nil
ADS_MobileCharger.updateStationCables(truck)
assert(visibility.dailyParked7 == true, "a disconnected charger shows the Daily's parked mesh")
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
do
    local holder = oil.spec_tethered.attachedHolder
    local preview
    for _, point in ipairs(Station.getHolderPoints(player, truck, true, true)) do
        if point.holder == holder then preview = point end
    end
    assert(preview and preview.previewOnly and not preview.reachable and preview.distance < preview.reach)
    for _, point in ipairs(Station.getHolderPoints(player, truck, true)) do
        assert(point.holder ~= holder, "a display preview does not enter the normal holder search")
    end

    local can = {getCarryingPlayer = function() return player end}
    local oldCanisters = ADS_Canisters
    ADS_Canisters = {
        isCanisterHandTool = function(tool) return tool == can end,
        getHeldPourFluid = function() return 10, 5 end,
        getContentInfo = function() return {} end,
    }
    local filler = assert(Station.getGunPoint(can, truck, true))
    assert(filler.slot == 1 and filler.previewOnly and not filler.reachable and not filler.aimed)
    assert(Station.getGunPoint(can, truck) == nil)
    player.farmId = 1
    assert(not Station.canReachSlot(truck, filler.slot, player))
    bays[5] = false
    assert(Station.getGunPoint(can, truck, true) == nil)
    for _, point in ipairs(Station.getHolderPoints(player, truck, true, true)) do
        assert(point.holder ~= holder, "a closed bay conceals its holder from both sides")
    end
    bays[5] = true
    playerPosition = {0, 0, -2.5}
    assert(Station.canReachSlot(truck, filler.slot, player))
    filler = assert(Station.getGunPoint(can, truck, true))
    assert(filler.reachable and not filler.previewOnly)
    Station.activateHolderPoint(player, preview)
    assert(player.tool == nil and holder:getHandTool() == oil, "a stale preview cannot activate after crossing sides")
    ADS_Canisters = oldCanisters
end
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
assert(select(2, Station.canCloseServiceBay(truck, 2)) == truck, "the connected outlet is the return target")
truck.adsPowerOutlet = {}
assert(Station.canCloseServiceBay(truck, 2))

do
    charger:setHolder(player)
    local ropes = chargerLeads.cables.ropes
    assert(visibility.dailyParked7 == false and ropes.pos ~= nil and ropes.neg ~= nil)
    chargerSpec.connectedVehicleA = {}
    charger:setHolder(chargerHolder)
    assert(visibility.dailyParked7 == false and chargerLeads.cables.ropes == ropes,
        "returning a connected tool to the holder keeps only its deployed leads")
    assert(not Station.canCloseServiceBay(truck, 2), "parked chassis leads keep their shutter open")
    assert(select(2, Station.canCloseServiceBay(truck, 2)) == chargerHolder)
    chargerSpec.connectedVehicleA = nil
    ADS_MobileCharger.updateStationCables(truck)
    assert(visibility.dailyParked7 == true and not chargerLeads.cables and deleted[ropes.pos] and deleted[ropes.neg])
    assert(Station.canCloseServiceBay(truck, 2))
end

local function aimLocker(node)
    local x, y, z = unpack(nodes[node])
    player.targeter = {getLastLookRay = function()
        local px, _, pz = unpack(playerPosition)
        return px, y, pz, x - px, 0, z - pz
    end}
end
local rearLocker, frontLocker = "dailyLockerMarkerA", "dailyLockerMarkerB"
local Box = ADS_VehicleToolBox
playerPosition = {1.5, 0, -3.55}
assert(Station.getStorageDisplayMarker(truck, player) == nil)
assert(Station.getStorageDisplayMarker(truck, player, true) == nil)
bays[3], bays[4] = true, true
assert(Station.getStorageDisplayMarker(truck, player) == nil, "both banks are outside the right-hand shutter")
local locker, gap, previewOnly = Station.getStorageDisplayMarker(truck, player, true)
assert(locker == rearLocker and gap > 0 and previewOnly and Box.getAccessBlock(truck, player, 0) ~= nil)
playerPosition = {-1.6, 0, -4.13}
local first, count = Box.getSlotRange(truck, player)
assert(first == 1 and count == 12, "without a look ray, the closer bank wins")
aimLocker(frontLocker)
first, count = Box.getSlotRange(truck, player)
assert(first == 13 and count == 12)
assert(Station.getStorageDisplayMarker(truck, player) == frontLocker)
assert(Station.getStorageDisplayMarker(truck, player, true) == frontLocker
    and not select(3, Station.getStorageDisplayMarker(truck, player, true)))
assert(Station.getCompartmentIndex(truck, player) == 2)

ADS_ServicePointHud = {isCaseWheelOpenOn = function(target, carrier, includeItemActions)
    return target == truck and carrier == player and includeItemActions
end}
aimLocker(rearLocker)
assert(Station.getStorageMarker(truck, player) == frontLocker, "aiming at sectors keeps the active bank")
assert(Station.getCompartmentIndex(truck, player) == 2)
ADS_ServicePointHud = nil
first, count = Box.getSlotRange(truck, player)
assert(first == 1 and count == 12)
assert(Station.getStorageDisplayMarker(truck, player) == rearLocker)
bays[4] = false
assert(Station.getStorageDisplayMarker(truck, player) == nil, "opening ShutterTools does not expose either locker")
assert(Station.getCompartmentIndex(truck, player) == nil)
assert(select(2, Box.getSlotRange(truck, player)) == 0)
player.targeter = nil
assert(not Station.setCraneServer(truck, player, true))
playerPosition = {-0.25, 0, -2}
local switches = 0
for _, point in ipairs(Station.getHolderPoints(player, truck, true, true)) do
    if point.station ~= nil then
        assert(point.previewOnly and not point.reachable and point.motion == nil)
        switches = switches + 1
    end
end
assert(switches == 2 and not Station.setWorkLightsServer(truck, player, true))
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
-- The native type-1 switch is shared with the side panel on a motorized Daily.
do
    local oldBits = bit32
    bit32 = {
        band = function(mask, bits)
            local work = mask % 4 >= 2 and 2 or 0
            return bits == 2 and work or mask - work
        end,
        bor = function(mask, bits) assert(bits == 2 and mask % 4 < 2) return mask + 2 end,
        bnot = function(bits) assert(bits == 2) return -3 end,
    }
    local mask, sent = 9, 0
    function truck:getLightsTypesMask() return mask end
    function truck:setLightsTypesMask(nextMask)
        mask, sent = nextMask, sent + 1
        Station.onLightsTypesMaskChanged(self, mask)
    end
    assert(Station.setWorkLightsServer(truck, player, true))
    assert(Station.setWorkLightsServer(truck, player, true))
    assert(mask == 11 and sent == 1 and visibility.skidWorkLights)
    assert(Station.setWorkLightsServer(truck, player, false))
    assert(mask == 9 and sent == 2 and not visibility.skidWorkLights)
    truck:setLightsTypesMask(3)
    assert(truck[specKey].workLightsOn and visibility.skidWorkLights and not visibility.skidSideLightsOff)
    truck:setLightsTypesMask(5)
    assert(not truck[specKey].workLightsOn and not visibility.skidWorkLights and visibility.skidRearLightOff)
    truck.setLightsTypesMask, truck.getLightsTypesMask, bit32 = nil, nil, oldBits
end
assert(Station.setCraneServer(truck, player, true))
assert(Station.setCraneServer(truck, player, true))
assert(Station.setCraneServer(truck, player, false))
assert(Station.setCraneServer(truck, player, true))
assert(#played == 5 and played[1] == on and played[2] == off and played[3] == on and played[4] == off and played[5] == on)
local craneDuration = ADS_Config.FIELD_SERVICE_SKID.DAILY_CRANE_DURATION_MS
Station.onUpdate(truck, craneDuration)
assert(craneProgress == 1 and Station.isWorkshopCraneReady(truck))
assert(not Station.isWorkshopHeavyCraneReady(truck))

truck.lastSpeedReal = 0.001
Station.onUpdate(truck, craneDuration)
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
local function checkCraneMarker(title, motion)
    local points = Station.getHolderPoints(player, truck)
    for _, point in ipairs(points) do
        if point.craneDeployed ~= nil then
            assert(point.title == title and point.motion == motion, "Daily marker follows the live crane position")
            return
        end
    end
    error("missing Daily crane marker")
end
local quarter = craneDuration / 4
for i = 1, 3 do Station.onUpdate(truck, quarter) end
checkCraneMarker("ads_sd_crane_deploying", 0.75)
assert(played[9] == drive and #played == 9 and stops == 0)
Station.onUpdate(truck, quarter)
assert(stops == 1)
assert(Station.isWorkshopCraneReady(truck))
assert(Station.setCraneServer(truck, player, false))
assert(not Station.isWorkshopCraneReady(truck), "manual folding withdraws the crane immediately")
Station.onUpdate(truck, quarter)
checkCraneMarker("ads_sd_crane_folding", 0.25)
for i = 1, 3 do Station.onUpdate(truck, quarter) end
checkCraneMarker("ads_skid_crane_deploy", nil)
assert(played[11] == drive and #played == 11 and stops == 2)

-- A reconfigured Daily must get its capability from the actual shop
-- selection. Neither a forged request nor a missing foot can grant it.
do
    local original = truck[specKey]
    local function configure(id)
        truck[specKey] = {}
        truck.configurations = {design9 = id}
        truck.isClient = false
        Station.onLoad(truck)
        assert(truck[specKey].craneType == id)
    end
    configure(2)
    assert(truck[specKey].craneSwitch == nil)
    assert(not Station.setCraneServer(truck, player, true))
    assert(not Station.isWorkshopCraneReady(truck) and not Station.isWorkshopHeavyCraneReady(truck))
    configure(3)
    local feetReach, checks, warnings = false, 0, 0
    player.userId = 12
    ADS_FieldServiceSkidCraneEvent = {notifyUnsupported = function(station, userId)
        assert(station == truck and userId == 12)
        warnings = warnings + 1
    end}
    truck.adsCanSetDailySupports = function(_, heavy)
        assert(heavy)
        checks = checks + 1
        return feetReach
    end
    assert(not Station.setCraneServer(truck, player, true))
    assert(warnings == 1)
    feetReach = true
    assert(Station.setCraneServer(truck, player, true))
    Station.onUpdate(truck, quarter)
    assert(not Station.isWorkshopCraneReady(truck) and not Station.isWorkshopHeavyCraneReady(truck))
    feetReach = false
    Station.onUpdate(truck, craneDuration)
    assert(not truck[specKey].craneDeployed and not Station.isWorkshopCraneReady(truck))
    assert(warnings == 2)
    Station.onUpdate(truck, craneDuration)
    feetReach = true
    assert(Station.setCraneServer(truck, player, true))
    Station.onUpdate(truck, craneDuration)
    assert(Station.isWorkshopCraneReady(truck) and Station.isWorkshopHeavyCraneReady(truck))
    local interval = ADS_Config.FIELD_SERVICE_SKID.DAILY_SUPPORT_CHECK_MS
    checks = 0
    Station.onUpdate(truck, interval - 1)
    assert(checks == 0)
    Station.onUpdate(truck, 2)
    assert(checks == 1 and warnings == 2)
    feetReach = false
    Station.onUpdate(truck, interval - 1)
    assert(checks == 2 and warnings == 3 and not truck[specKey].craneDeployed)
    assert(not Station.isWorkshopCraneReady(truck) and not Station.isWorkshopHeavyCraneReady(truck))
    Station.onUpdate(truck, craneDuration)
    Station.onUpdate(truck, craneDuration)
    assert(checks == 2 and warnings == 3 and truck[specKey].craneProgress == 0)
    feetReach = true
    assert(Station.setCraneServer(truck, player, true))
    Station.onUpdate(truck, craneDuration)
    assert(Station.setCraneServer(truck, player, false))
    assert(not Station.isWorkshopCraneReady(truck) and not Station.isWorkshopHeavyCraneReady(truck))
    Station.onUpdate(truck, craneDuration)
    truck.adsCanSetDailySupports, truck.configurations, truck[specKey] = nil, nil, original
    truck.isClient = true
end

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

-- A remote take is scoped to the client's selected bank even when the
-- server has an older player position that would select the other bank.
local taken, requested
ADS_Canisters.canTakeIntoHands = function() return true end
ADS_Canisters.isGrippable = function() return true end
ADS_Canisters.gripStoredServer = function(_, item)
    taken = item
    return true
end
ADS_VehicleToolBoxEvent = {
    sendRequest = function(vehicle, action, item, compartment)
        assert(vehicle == truck and action == 1 and item == items[17])
        requested = compartment
    end,
    broadcastState = function() end,
    sendFeedback = function() end,
}
local server = g_server
g_server, player.driving, bays[4] = nil, nil, true
playerPosition = {-2, 0, -3.55}
aimLocker(frontLocker)
assert(Box.request(truck, 1, items[17]) and requested == 2)

g_server, g_localPlayer, player.targeter = server, nil, nil
local connection = {}
playerPosition = {-2, 0, -4.2}
assert(select(1, Box.getSlotRange(truck, player)) == 1)
assert(not Box.requestServer(truck, player, 1, connection, items[17], 0))
assert(not Box.requestServer(truck, player, 1, connection, items[17], 3))
playerPosition = {-2, 0, -5.7}
assert(not Box.requestServer(truck, player, 1, connection, items[17], requested),
    "a selected bank outside server tolerance must not fall through to the other bank")
assert(taken == nil)
playerPosition = {-2, 0, -4.2}
assert(Box.requestServer(truck, player, 1, connection, items[17], requested))
assert(taken == items[17] and Box.getSlots(truck)[1] == items[1])

g_localPlayer = player
aimLocker(rearLocker)
assert(Box.request(truck, 1, items[1]) and taken == items[1], "the listen host uses the same bank selection")

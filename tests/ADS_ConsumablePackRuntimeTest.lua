-- Focused pallet cargo and ADS_ConsumablePack runtime-state tests.
-- Run with: node tmp/lua-check/run-lua.js tests/ADS_ConsumablePackRuntimeTest.lua

local function assertEqual(actual, expected, message)
    if actual ~= expected then
        error(string.format("%s: expected %s, got %s", message, tostring(expected), tostring(actual)))
    end
end

math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end

g_currentModName = "FS25_AdvancedDamageSystem"
Vehicle = { xmlSchema = {}, xmlSchemaSavegame = {} }
SpecializationUtil = {}
XMLValueType = {}
ClassIds = { SHAPE = 1 }
VehiclePropertyState = { OWNED = 1 }
VehicleLoadingState = { OK = 1, ERROR = 2 }
ADS_Electrical = { DEFAULTS = { BATTERY_SOC = 0.9 } }
AdvancedDamageSystem = {
    sanitizeNumber = function(value, fallback, minimum, maximum)
        return math.clamp(tonumber(value) or fallback, minimum, maximum)
    end
}
ADS_Config = { HAND_TOOLS = { CANISTER_GRIP_MAX_DISTANCE = 3 }, USED_FLUIDS = {MAX_CARRY_MASS_KG = 100} }
ADS_ServiceMaterial = { setCost = function() end, transferCost = function() end }

local compoundStates = {}
local compoundChanges = 0
function getIsCompoundChild(node)
    return compoundStates[node] == true
end
function setIsCompoundChild(node, state)
    compoundStates[node] = state
    compoundChanges = compoundChanges + 1
end
function setVisibility() end
function getShapeIsCPUMesh() return true end
function getNumOfChildren() return 0 end
function setMass() end
function setCenterOfMass() end
local triggerScales, triggerPositions = {}, {}
function setScale(node, x, y, z) triggerScales[node] = { x, y, z } end
function setTranslation(node, x, y, z) triggerPositions[node] = { x, y, z } end
function localToWorld(_, x, y, z) return x, y, z end

local nodePositions = {}
function getWorldTranslation(node)
    local position = nodePositions[node] or { 0, 0, 0 }
    return position[1], position[2], position[3]
end

MathUtil = {
    vector3Length = function(x, y, z)
        return math.sqrt(x * x + y * y + z * z)
    end
}

ADS_OilBarrels = {
    initCollision = function() end,
    setCollisionEnabled = function(entry, enabled)
        entry.enabled = enabled
    end
}
ADS_Canisters = {
    QUALITY_BY_FILL_UNIT_CONFIG = { "LIZARD", "ORIGINAL", "PREMIUM" },
    GRADE_BY_DESIGN_CONFIG = { "S", "M", "L" },
    FEEDBACK = { UNAVAILABLE = 1 },
    sendFeedback = function() end
}

local storeItem = {
    configurations = {
        multipleItemPurchaseAmount = {
            [1] = { name = "1" }, [2] = { name = "2" }, [3] = { name = "3" },
            [4] = { name = "4" }, [5] = { name = "6" }, [6] = { name = "8" },
            [7] = { name = "10" }, [8] = { name = "12" }
        }
    }
}
g_storeManager = { getItemByXMLFilename = function() return storeItem end }
g_currentMission = { accessHandler = { canPlayerAccess = function() return true end } }
g_server = {}

local loadingData
VehicleLoadingData = {
    new = function()
        loadingData = {}
        function loadingData:setFilename(value) self.filename = value end
        function loadingData:setConfigurations(value) self.configurations = value end
        function loadingData:setPosition(x, y, z) self.position = { x, y, z } end
        function loadingData:setPropertyState(value) self.propertyState = value end
        function loadingData:setOwnerFarmId(value) self.ownerFarmId = value end
        function loadingData:load(callback, target, arguments)
            self.callback, self.target, self.arguments = callback, target, arguments
        end
        return loadingData
    end
}

dofile("scripts/core/ADS_Consumables.lua")
dofile("scripts/items/ADS_ConsumablePack.lua")

local SPEC = "spec_FS25_AdvancedDamageSystem.adsConsumablePack"
local nextNode = 1
local function collisionEntry()
    local node = nextNode
    nextNode = nextNode + 1
    compoundStates[node] = true
    return { collision = node }
end

local function makeVehicle(gradeIndex, remainingCount, isPallet, targetId)
    local grades = {}
    for grade = 1, 3 do
        local slots = {}
        for slot = 1, 12 do
            slots[slot] = { node = nextNode + 1000, labels = 0, collisions = { collisionEntry() }, meshNodes = { nextNode + 4000 } }
        end
        grades[grade] = {
            name = ADS_Canisters.GRADE_BY_DESIGN_CONFIG[grade],
            mass = grade,
            size = { 0.4 * grade, 0.15 * grade, 0.2 * grade },
            single = nextNode + 2000,
            singleLabels = 0,
            singleCollisions = { collisionEntry() },
            singleMeshNodes = { nextNode + 5000 },
            stack = nextNode + 3000,
            slots = slots
        }
    end

    local palletCollisions = {}
    for index = 1, 4 do
        palletCollisions[index] = collisionEntry()
    end

    local vehicle = {
        isDeleted = false,
        isServer = true,
        rootNode = 500,
        configFileName = "objects/test.xml",
        configurations = { design = gradeIndex, design2 = 2, multipleItemPurchaseAmount = isPallet and 8 or 1 },
        supportsPickUp = true,
        components = { { node = 700 } },
        spec_mountable = {},
        raiseDirtyFlags = function(self) self.dirtyRaised = true end,
        setMassDirty = function(self) self.massDirty = true end,
        getOwnerFarmId = function() return 7 end
    }
    vehicle[SPEC] = {
        targetId = targetId or "battery",
        handToolFilename = "objects/partHand.xml",
        palletNode = 800,
        stacksNode = 801,
        mountTrigger = 802,
        mountTriggerSize = { 1.3, 1, 0.9 },
        palletCollisions = palletCollisions,
        grades = grades,
        isPallet = isPallet,
        remainingCount = remainingCount,
        state = targetId == "airFilter" and { clogging = 0.2, permanentClogging = 0.1 } or { health = 0.7, soc = 0.8 },
        dirtyFlag = 16
    }
    return vehicle
end

local function countActive(vehicle)
    local active = 0
    local spec = vehicle[SPEC]
    for _, entry in ipairs(spec.palletCollisions) do
        active = active + (getIsCompoundChild(entry.collision) and 1 or 0)
    end
    for _, grade in ipairs(spec.grades) do
        for _, entry in ipairs(grade.singleCollisions) do
            active = active + (getIsCompoundChild(entry.collision) and 1 or 0)
        end
        for _, slot in ipairs(grade.slots) do
            for _, entry in ipairs(slot.collisions) do
                active = active + (getIsCompoundChild(entry.collision) and 1 or 0)
            end
        end
    end
    return active
end

-- Every grade and every possible remaining count keeps only the pallet and
-- exact visible slots in the compound. A second application is a no-op for
-- compound membership.
for gradeIndex = 1, 3 do
    for remainingCount = 0, 12 do
        local vehicle = makeVehicle(gradeIndex, remainingCount, true)
        ADS_ConsumablePack.applyConfiguration(vehicle)
        assertEqual(countActive(vehicle), 4 + remainingCount,
            string.format("pallet compound children grade %d count %d", gradeIndex, remainingCount))
        assertEqual(vehicle.supportsPickUp, true, "pallet supports native pickup; the total-mass gate decides lifting")
        compoundChanges = 0
        ADS_ConsumablePack.applyConfiguration(vehicle)
        assertEqual(compoundChanges, 0, "unchanged pallet configuration does not rebuild compound membership")
    end

    local single = makeVehicle(gradeIndex, 1, false)
    single.components[1].mrDefaultMass = 99
    ADS_ConsumablePack.applyConfiguration(single)
    assertEqual(countActive(single), 1, "single has exactly one configured collider")
    assertEqual(single.supportsPickUp, true, "single preserves vanilla pickup support")
    local size = single[SPEC].grades[gradeIndex].size
    assertEqual(triggerScales[802][1], size[1] / 1.3, "single trigger width follows grade")
    assertEqual(triggerScales[802][2], size[2], "single trigger height follows grade")
    assertEqual(triggerScales[802][3], size[3] / 0.9, "single trigger length follows grade")
    assertEqual(triggerPositions[802][2], size[2] * 0.5, "single trigger stays inside the part")
    assertEqual(single.spec_mountable.additionalMountDistance, 0.35, "single uses canister mount reach")
    assertEqual(single.components[1].mrDefaultMass, 12 / 1000, "MoreRealistic base mass respects loose-part physics floor")
end

-- Carrying uses the real configured total mass after extraction, including
-- the 20 kg carrier, rather than just the number or mass of its cargo.
for _, cargo in ipairs({
    {mass = 12, count = 8, target = "motorOil"},
    {mass = 29, count = 4, target = "uttoOil"},
    {mass = 34, count = 4, target = "coolant"},
    {mass = 38, count = 4, target = "battery"},
    {mass = 1, count = 12, target = "airFilter"}
}) do
    local carrier = makeVehicle(1, cargo.count, true, cargo.target)
    carrier[SPEC].grades[1].mass = cargo.mass
    carrier.getTotalMass = function(self) return self.components[1].defaultMass end
    for count = cargo.count, 0, -1 do
        carrier[SPEC].remainingCount = count
        ADS_ConsumablePack.applyConfiguration(carrier)
        local expected = 20 + count * cargo.mass
        assertEqual(carrier:getTotalMass() * 1000, expected, "mass includes remaining cargo and empty pallet")
        assertEqual(ADS_ConsumablePack.getCanBePickedUp(carrier, function(v) return v.supportsPickUp end, {}), expected <= 100,
            "taking cargo off immediately updates the carrying limit")
        assertEqual(ADS_ConsumablePack.isGrippable(carrier), false, "native carrying does not grip the entire pallet as one part")
    end
end

-- A pallet keeps its carrier identity down to zero and only retains stock value.
local pricedPallet = makeVehicle(1, 12, true)
for count = 12, 0, -1 do
    pricedPallet[SPEC].remainingCount = count
    ADS_ConsumablePack.applyConfiguration(pricedPallet)
    assertEqual(countActive(pricedPallet), 4 + count, "progressive extraction removes exactly one slot")
    assertEqual(ADS_ConsumablePack.getSellPrice(pricedPallet, function() return 1200 end), count * 100,
        "pallet resale equals remaining stock value")
    assertEqual(ADS_ConsumablePack.isGrippable(pricedPallet), false, "last part does not turn pallet into loose item")
end
local pricedSingle = makeVehicle(1, 1, false)
assertEqual(ADS_ConsumablePack.getSellPrice(pricedSingle, function() return 100 end), 100, "single resale unchanged")
assertEqual(ADS_ConsumablePack.getFillUnitCapacity(pricedSingle, function() return nil end, 1), nil,
    "part packs preserve the native capacity result")

-- Remaining count and part state use a strict, shared stream order.
local stream = {}
local readIndex = 1
function streamWriteUIntN(_, value, bits) stream[#stream + 1] = { "uint", value, bits } end
function streamWriteFloat32(_, value) stream[#stream + 1] = { "float", value } end
function streamReadUIntN(_, bits)
    local token = stream[readIndex]
    readIndex = readIndex + 1
    assertEqual(token[1], "uint", "remaining count stream type")
    assertEqual(token[3], bits, "remaining count stream bits")
    return token[2]
end
function streamReadFloat32()
    local token = stream[readIndex]
    readIndex = readIndex + 1
    assertEqual(token[1], "float", "part state stream type")
    return token[2]
end
local writePartCount, readPartCount = streamWriteUIntN, streamReadUIntN

local source = makeVehicle(2, 9, true, "battery")
ADS_ConsumablePack.onWriteStream(source, 1, nil)
local receiver = makeVehicle(2, 12, true, "battery")
ADS_ConsumablePack.onReadStream(receiver, 1, nil)
assertEqual(receiver[SPEC].remainingCount, 9, "remaining count stream round trip")
assertEqual(receiver[SPEC].state.health, 0.7, "battery health stream round trip")
assertEqual(receiver[SPEC].state.soc, 0.8, "battery charge stream round trip")
assertEqual(countActive(receiver), 13, "streamed count immediately updates compound membership")

-- Extraction serializes requests, spawns an amount-one vehicle with matching
-- grade/quality, and commits exactly one count after a successful load.
local pallet = makeVehicle(3, 3, true)
nodePositions[pallet.rootNode] = { 1, 0, 0 }
local player = { rootNode = 600, farmId = 7, getPosition = function() return 0, 0, 0 end }
local grippedPart
ADS_Canisters.gripServer = function(_, part)
    grippedPart = part
    return true
end
assertEqual(ADS_ConsumablePack.extractPartServer(player, pallet, nil), true, "first extraction starts")
assertEqual(pallet[SPEC].extractionPending, true, "extraction reserves pallet")
assertEqual(ADS_ConsumablePack.extractPartServer(player, pallet, nil), false, "concurrent extraction is rejected")
assertEqual(loadingData.configurations.design, 3, "extracted part keeps grade")
assertEqual(loadingData.configurations.design2, 2, "extracted part keeps quality")
assertEqual(loadingData.configurations.multipleItemPurchaseAmount, 1, "extracted part uses amount-one config")

local part = { isDeleted = false, delete = function(self) self.isDeleted = true end }
loadingData.callback(loadingData.target, { part }, VehicleLoadingState.OK, loadingData.arguments)
assertEqual(pallet[SPEC].remainingCount, 2, "successful extraction decrements once")
assertEqual(pallet[SPEC].extractionPending, false, "successful extraction releases reservation")
assertEqual(grippedPart, part, "successful extraction enters existing grip lifecycle")
assertEqual(pallet.dirtyRaised, true, "successful extraction raises the count dirty flag")
assertEqual(countActive(pallet), 6, "successful extraction removes one physical slot")

local failedPallet = makeVehicle(1, 2, true)
nodePositions[failedPallet.rootNode] = { 1, 0, 0 }
assertEqual(ADS_ConsumablePack.extractPartServer(player, failedPallet, nil), true, "failed-load extraction starts")
loadingData.callback(loadingData.target, {}, VehicleLoadingState.ERROR, loadingData.arguments)
assertEqual(failedPallet[SPEC].remainingCount, 2, "failed load preserves pallet count")
assertEqual(failedPallet[SPEC].extractionPending, false, "failed load releases reservation")

-- Losing access during loading cancels the extraction without consuming stock.
assertEqual(ADS_ConsumablePack.extractPartServer(player, failedPallet, nil), true, "access-loss extraction starts")
g_currentMission.accessHandler.canPlayerAccess = function() return false end
local rejectedPart = { delete = function(self) self.isDeleted = true end }
loadingData.callback(loadingData.target, { rejectedPart }, VehicleLoadingState.OK, loadingData.arguments)
assertEqual(failedPallet[SPEC].remainingCount, 2, "lost access preserves stock")
assertEqual(rejectedPart.isDeleted, true, "lost access cleans up spawned part")
g_currentMission.accessHandler.canPlayerAccess = function() return true end

-- Failed hand-proxy acquisition leaves the extracted part available in the world.
ADS_Canisters.gripServer = function() return false end
local lastPallet = makeVehicle(1, 1, true)
assertEqual(ADS_ConsumablePack.extractPartServer(player, lastPallet, nil), true, "last extraction starts")
assert(loadingData.position[1] ~= 0 or loadingData.position[3] ~= 0, "spawn must not be inside player")
local loosePart = { isDeleted = false, delete = function(self) self.isDeleted = true end }
loadingData.callback(loadingData.target, { loosePart }, VehicleLoadingState.OK, loadingData.arguments)
assertEqual(lastPallet[SPEC].remainingCount, 0, "last extraction empties pallet")
assertEqual(loosePart.isDeleted, false, "failed grip retains loose part")
assertEqual(ADS_ConsumablePack.isExtractablePallet(lastPallet), false, "empty pallet refuses extraction")

-- Canister pallets extract an existing filled loose item, never another pack.
-- Count is the only saved/networked cargo state; the loose item owns the fluid.
local previousSetCost, previousTransferCost = ADS_ServiceMaterial.setCost, ADS_ServiceMaterial.transferCost
local previousGrip = ADS_Canisters.gripServer
local transferredCost
ADS_ServiceMaterial.setCost = function(part, value) part.cost = value end
ADS_ServiceMaterial.transferCost = function(source, part, amount, total)
    transferredCost = source.cost * amount / total
    source.cost, part.cost = source.cost - transferredCost, part.cost + transferredCost
end
ADS_Canisters.gripServer = function(_, part) grippedPart = part; return true end
local oldPartsShop = ADS_PartsShop
ADS_PartsShop = { getResaleInfo = function(object)
    return {value = object[SPEC].remainingCount * 100}
end }
for _, fluid in ipairs({ "motorOil", "uttoOil", "coolant" }) do
    for _, liters in ipairs({ 10, 30 }) do
        for quality = 1, 3 do
            local cargo = makeVehicle(1, 2, true, fluid)
            local cargoSpec = cargo[SPEC]
            cargoSpec.looseItemFilename = "objects/canister/items/" .. fluid .. (liters == 30 and "30" or "") .. ".xml"
            cargoSpec.litersPerItem, cargoSpec.state, cargo.cost = liters, {}, 200
            cargo.configurations.fillUnit, cargo.configurations.design2 = quality, 1
            cargo.configurations.multipleItemPurchaseAmount = 2
            assertEqual(select(2, ADS_ConsumablePack.getSelection(cargo)), ADS_Canisters.QUALITY_BY_FILL_UNIT_CONFIG[quality], "canister quality uses fillUnit")
            assertEqual(ADS_ConsumablePack.getPartState(cargo), nil, "fixed fluid cargo is not a replaceable part")
            assertEqual(ADS_ConsumablePack.takePartServer(cargo), nil, "workshop cannot install fixed canister cargo")
            assertEqual(ADS_ConsumablePack.isGrippable(cargo), false, "loaded carrier cannot enter firm grip")
            assertEqual(ADS_ConsumablePack.getSellPrice(cargo, function() return 200 end), 200, "fluid cargo retains stock resale")
            assertEqual(ADS_ConsumablePack.getFillUnitCapacity(cargo, function() return nil end, 1), liters * 2, "shop preview gets a numeric total cargo volume")
            assertEqual(ADS_ConsumablePack.getFillUnitCapacity(cargo, function() return nil end, 2), nil, "no additional fill unit is invented")
            for remaining = 2, 1, -1 do
                assertEqual(ADS_ConsumablePack.extractPartServer(player, cargo, nil), true, "canister extraction starts")
                assertEqual(ADS_ConsumablePack.extractPartServer(player, cargo, nil), false, "parallel fluid extraction is rejected")
                assertEqual(loadingData.filename, cargoSpec.looseItemFilename, "correct fluid and size file")
                assertEqual(loadingData.ownerFarmId, 7, "canister retains farm ownership")
                assertEqual(loadingData.configurations.fillUnit, quality, "extracted canister retains quality")
                assertEqual(loadingData.configurations.multipleItemPurchaseAmount, nil, "single canister has no pallet amount")
                local canister = { delete = function(self) self.isDeleted = true end }
                loadingData.callback(loadingData.target, {canister}, VehicleLoadingState.OK, loadingData.arguments)
                assertEqual(grippedPart, canister, "filled canister enters normal grip")
                assertEqual(cargoSpec.remainingCount, remaining - 1, "one canister removed per extraction")
                assertEqual(ADS_ConsumablePack.getFillUnitCapacity(cargo, function() return nil end, 1), liters * (remaining - 1), "volume follows remaining canisters")
                assertEqual(canister.cost, 100, "purchase cost transfers once per canister")
                assertEqual(cargoSpec.isPallet, true, "last canister does not replace the carrier")
            end
            assertEqual(cargo.cost, 0, "empty pallet retains no material purchase cost")
            assertEqual(ADS_ConsumablePack.isEmptyPallet(cargo), true, "empty canister pallet can be disposed")
            stream, readIndex = {}, 1
            ADS_ConsumablePack.onWriteStream(cargo, 1, nil)
            assertEqual(#stream, 1, "fluid pallet streams only the existing count field")
            local receiver = makeVehicle(1, 2, true, fluid)
            receiver[SPEC].looseItemFilename, receiver[SPEC].state = cargoSpec.looseItemFilename, {}
            ADS_ConsumablePack.onReadStream(receiver, 1, nil)
            assertEqual(receiver[SPEC].remainingCount, 0, "empty fluid pallet count reaches client")
            assertEqual(readIndex, #stream + 1, "canister pallet stream is symmetrical")
            local saved = {}
            ADS_ConsumablePack.saveToXMLFile(cargo, {setValue = function(_, key, value) saved[key] = value end}, "pallet")
            assertEqual(saved["pallet#remainingCount"], 0, "empty pallet count is saved")
            assertEqual(saved["pallet#health"], nil, "fluid pallet adds no part condition fields")
        end
    end
end
ADS_PartsShop, ADS_Canisters.gripServer = oldPartsShop, previousGrip
ADS_ServiceMaterial.setCost, ADS_ServiceMaterial.transferCost = previousSetCost, previousTransferCost

-- Schema registration must use the mod name captured when this module loaded.
local registered = {}
function Vehicle.xmlSchema:setXMLSpecializationType() end
function Vehicle.xmlSchema:register() end
function Vehicle.xmlSchemaSavegame:register(_, key) registered[key] = true end
g_currentModName = "DifferentModDuringRegistration"
ADS_ConsumablePack.initSpecialization()
local saveKey = "vehicles.vehicle(0).FS25_AdvancedDamageSystem.adsConsumablePack"
assert(registered["vehicles.vehicle(?).FS25_AdvancedDamageSystem.adsConsumablePack#remainingCount"])
assert(registered["vehicles.vehicle(?).FS25_AdvancedDamageSystem.adsConsumablePack#health"])

-- Exercise the real onLoad path with saved and legacy data, not just stream helpers.
Utils = { getFilename = function(name) return name end }
function getHasClassId() return true end
local function loadVehicle(targetId, savedValues, mountOptions, meshOptions)
    local vehicle = makeVehicle(2, 12, true, targetId)
    local previous = vehicle[SPEC]
    local values, lists = {}, {}
    local key = "vehicle.adsConsumablePack"
    values[key .. "#targetId"] = targetId
    values[key .. "#handTool"] = "partHand.xml"
    if mountOptions ~= nil then
        vehicle.isServer = mountOptions.isServer
        vehicle.configurations.multipleItemPurchaseAmount = mountOptions.isPallet and 8 or 1
        vehicle.spec_mountable.dynamicMountTriggerId = 802
        values["vehicle.dynamicMount#triggerNode"] = 802
        values[key .. "#palletMountTrigger"] = 803
        values[key .. "#palletCollision"] = 900
    end
    lists[key .. ".grade"] = {}
    for index, grade in ipairs(previous.grades) do
        local gradeKey = key .. ".grade(" .. (index - 1) .. ")"
        table.insert(lists[key .. ".grade"], gradeKey)
        values[gradeKey .. "#name"] = grade.name
        values[gradeKey .. "#mass"] = grade.mass
        values[gradeKey .. "#singleCollision"] = grade.singleCollisions[1].collision
        values[gradeKey .. "#single"] = grade.singleMeshNodes[1]
        values[gradeKey .. "#singleLabels"] = 0
        if meshOptions ~= nil and index == 1 then
            values[gradeKey .. "#single"] = meshOptions.root
            values[gradeKey .. "#singleLabels"] = meshOptions.labels
        end
        lists[gradeKey .. ".slot"] = {}
        for slotIndex, slot in ipairs(grade.slots) do
            local slotKey = gradeKey .. ".slot(" .. (slotIndex - 1) .. ")"
            table.insert(lists[gradeKey .. ".slot"], slotKey)
            values[slotKey .. "#collision"] = slot.collisions[1].collision
            values[slotKey .. "#node"] = slot.meshNodes[1]
            values[slotKey .. "#labels"] = 0
        end
    end
    vehicle.xmlFile = {
        getValue = function(_, name, default) if values[name] ~= nil then return values[name] end return default end,
        iterator = function(_, name) return ipairs(lists[name] or {}) end
    }
    vehicle.getNextDirtyFlag = function() return 16 end
    local savedXML = {
        getValue = function(_, name, default)
            if savedValues[name] ~= nil then return savedValues[name] end
            return default
        end
    }
    ADS_ConsumablePack.onLoad(vehicle, { xmlFile = savedXML, key = "vehicles.vehicle(0)" })
    return vehicle
end

-- The pallet trigger is not a compound cargo collider; callback ownership is
-- switched only on the server, and a loose part retains its original trigger.
local triggerCallbacks, triggerMasks, removedTriggers = {}, {}, {}
function addTrigger(node, callback, target)
    assertEqual(callback, "mountableTriggerCallback", "vanilla mount callback")
    triggerCallbacks[node] = target
end
function removeTrigger(node) removedTriggers[node] = true end
function setCollisionFilterGroup(node, value) triggerMasks[node] = value end
function setCollisionFilterMask(node, value) triggerMasks[node] = value end
function getHasClassId(node) return node ~= 900 end
function getNumOfChildren(node) return node == 900 and 2 or 0 end
function getChildAt(_, index) return index == 0 and 901 or 803 end
for _, isServer in ipairs({ true, false }) do
    triggerCallbacks, triggerMasks, removedTriggers = {}, {}, {}
    local carrier = loadVehicle("battery", {}, { isServer = isServer, isPallet = true })
    assertEqual(carrier.spec_mountable.dynamicMountTriggerId, 803, "pallet uses vanilla low trigger")
    assertEqual(carrier[SPEC].mountTrigger, 803, "pallet presentation follows mount trigger")
    assertEqual(triggerCallbacks[803], isServer and carrier or nil, "only server registers pallet trigger")
    assertEqual(removedTriggers[802], isServer and true or nil, "only server removes old callback")
    assertEqual(triggerMasks[802], 0, "unused tall trigger cannot engage a fork")
    assertEqual(#carrier[SPEC].palletCollisions, 1, "trigger excluded from compound membership")
    assertEqual(carrier[SPEC].palletCollisions[1].collision, 901, "floor retained in compound")
    triggerCallbacks, triggerMasks, removedTriggers = {}, {}, {}
    local single = loadVehicle("airFilter", {}, { isServer = isServer, isPallet = false })
    assertEqual(single.spec_mountable.dynamicMountTriggerId, 802, "single retains its own trigger")
    assertEqual(triggerMasks[803], 0, "loose part cannot mount through pallet footprint")
    assertEqual(next(triggerCallbacks), nil, "single does not register a second trigger")
    assertEqual(next(removedTriggers), nil, "single keeps the original callback")
end
function getNumOfChildren() return 0 end

-- Belts use only occupied cargo and never accumulate nodes in the base array.
local baseMeshes = { 950 }
assertEqual(#ADS_ConsumablePack.getMeshNodes({ [SPEC] = {} }, function() return baseMeshes end), 1,
    "native visual callback can request belt meshes before part onLoad")
for _, count in ipairs({ 12, 1, 0 }) do
    local carrier = makeVehicle(2, count, true)
    local meshes = ADS_ConsumablePack.getMeshNodes(carrier, function() return baseMeshes end)
    assertEqual(#meshes, count + 1, "belt mesh count follows remaining stock")
    assertEqual(#baseMeshes, 1, "base belt mesh array is not mutated")
    if count > 0 then
        assertEqual(meshes[2], carrier[SPEC].grades[2].slots[1].meshNodes[1],
            "belts use only the selected size grade")
    end
end
local singleBelt = makeVehicle(3, 1, false)
local singleMeshes = ADS_ConsumablePack.getMeshNodes(singleBelt, function() return baseMeshes end)
assertEqual(#singleMeshes, 1, "single belt mesh has no hidden pallet")
assertEqual(singleMeshes[1], singleBelt[SPEC].grades[3].singleMeshNodes[1],
    "single belt uses CPU cargo geometry instead of its cooked collider")
singleBelt[SPEC].grades[3].singleMeshNodes = {}
assertEqual(#ADS_ConsumablePack.getMeshNodes(singleBelt, function() return baseMeshes end), 0,
    "missing CPU geometry never falls back to a physical collider")

-- Cache only CPU cargo shapes, even when a label is also marked CPU-capable.
local oldChildren, oldChildAt, oldClass, oldCPU, oldName = getNumOfChildren, getChildAt, getHasClassId, getShapeIsCPUMesh, getName
local tree = { [5001] = { 5002, 5003, 5004 }, [5002] = { 5005 } }
function getNumOfChildren(node) return #(tree[node] or {}) end
function getChildAt(node, index) return tree[node][index + 1] end
function getHasClassId(node) return tree[node] == nil end
function getShapeIsCPUMesh(node) return node ~= 5004 end
function getName() return "label_original" end
local cachedVehicle = loadVehicle("battery", {}, nil, {root = 5001, labels = 5002})
assertEqual(#cachedVehicle[SPEC].grades[1].singleMeshNodes, 1, "labels and non-CPU meshes excluded")
assertEqual(cachedVehicle[SPEC].grades[1].singleMeshNodes[1], 5003, "CPU visual retained")
getNumOfChildren, getChildAt, getHasClassId, getShapeIsCPUMesh = oldChildren, oldChildAt, oldClass, oldCPU
getName = oldName

for _, targetId in ipairs({ "battery", "airFilter" }) do
    local saved = {}
    local original = makeVehicle(2, 0, true, targetId)
    ADS_ConsumablePack.saveToXMLFile(original, { setValue = function(_, key, value) saved[key] = value end }, saveKey)
    local loaded = loadVehicle(targetId, saved)
    assertEqual(loaded[SPEC].remainingCount, 0, "empty pallet survives save/load")
    assertEqual(loaded[SPEC].isPallet, true, "empty pallet identity survives save/load")
    for field, value in pairs(original[SPEC].state) do
        assertEqual(loaded[SPEC].state[field], value, "saved part state retained")
    end
    local legacy = loadVehicle(targetId, {})
    assertEqual(legacy[SPEC].remainingCount, 12, "legacy save defaults to purchased count")
end

local legacyFilter = loadVehicle("airFilter", { [saveKey .. "#clogging"] = 0.6 })
assertEqual(legacyFilter[SPEC].state.clogging, 0.6, "legacy filter keeps its current condition")
assertEqual(legacyFilter[SPEC].state.permanentClogging, 0.6, "legacy filter adopts saved clogging as permanent")
local flooredFilter = loadVehicle("airFilter", {
    [saveKey .. "#clogging"] = 0.1, [saveKey .. "#permanentClogging"] = 0.4
})
assertEqual(flooredFilter[SPEC].state.clogging, 0.4, "loose filter cannot be cleaner than permanent clogging")

function streamWriteBool(_, value) stream[#stream + 1] = { "bool", value } return value end
function streamReadBool()
    local token = stream[readIndex]
    readIndex = readIndex + 1
    assertEqual(token[1], "bool", "update stream type")
    return token[2]
end
bit32 = { btest = function(a, b) return a == b end }
local clientConnection = { getIsServer = function() return false end }
local serverConnection = { getIsServer = function() return true end }
for _, targetId in ipairs({ "battery", "airFilter" }) do
    stream, readIndex = {}, 1
    local updated = makeVehicle(2, 11, true, targetId)
    local client = makeVehicle(2, 12, true, targetId)
    ADS_ConsumablePack.onWriteUpdateStream(updated, 1, clientConnection, 16)
    ADS_ConsumablePack.onReadUpdateStream(client, 1, 0, serverConnection)
    assertEqual(client[SPEC].remainingCount, 11, "update stream keeps arbitrary remaining count")
    assertEqual(readIndex, #stream + 1, "update reader consumes exactly writer data")
    stream, readIndex = {}, 1
    ADS_ConsumablePack.onWriteUpdateStream(updated, 1, clientConnection, 0)
    ADS_ConsumablePack.onReadUpdateStream(client, 1, 0, serverConnection)
    assertEqual(#stream, 1, "clean update writes only false marker")
end

-- The actual canister targeting/request path must admit pallets without making
-- them loose grippable objects, and reject an unauthorized server request.
g_currentModName = "FS25_AdvancedDamageSystem"
g_currentModDirectory = ""
dofile("scripts/items/ADS_BarrelPallet.lua")
local barrelSpec = "spec_FS25_AdvancedDamageSystem.adsBarrelPallet"
assertEqual(#ADS_BarrelPallet.getMeshNodes({ [barrelSpec] = {} }, function() return baseMeshes end), 1,
    "native visual callback can request belt meshes before barrel onLoad")
local barrelCarrier = {
    propertyState = VehiclePropertyState.OWNED,
    getFillUnitFillLevel = function(self) return self.liters end,
    [barrelSpec] = {
        litersPerBarrel = 200,
        barrels = {
            { collision = 960, tensionBeltNode = 970 }, { collision = 961, tensionBeltNode = 971 },
            { collision = 962, tensionBeltNode = 972 }, { collision = 963, tensionBeltNode = 973 }
        }
    }
}
for _, liters in ipairs({ 800, 401, 200, 0 }) do
    barrelCarrier.liters = liters
    local meshes = ADS_BarrelPallet.getMeshNodes(barrelCarrier, function() return baseMeshes end)
    assertEqual(#meshes, 1 + math.ceil(liters / 200), "barrel belts follow occupied drum places")
    assertEqual(#baseMeshes, 1, "barrel belts leave base mesh array unchanged")
    for index = 2, #meshes do
        assertEqual(meshes[index], 968 + index, "barrel belts use CPU hulls instead of physical colliders")
    end
end
barrelCarrier.liters = 800
barrelCarrier[barrelSpec].barrels[1].tensionBeltNode = nil
barrelCarrier[barrelSpec].barrels[2].tensionBeltNode = 0
assertEqual(#ADS_BarrelPallet.getMeshNodes(barrelCarrier, function() return baseMeshes end), 3,
    "missing belt hulls do not fall back to non-CPU colliders")
dofile("scripts/items/ADS_Canisters.lua")
ADS_Workshop = { canUseServiceTools = function()
    return g_currentMission.accessHandler:canPlayerAccess()
end }
HandToolHands = {}
local targetPallet = makeVehicle(1, 2, true)
nodePositions[targetPallet.rootNode] = { 1, 0, 0 }
g_currentMission.getNodeObject = function() return targetPallet end
player.targeter = { getClosestTargetedNodeFromType = function() return targetPallet.rootNode end }
assertEqual(ADS_Canisters.isGrippable(targetPallet), false, "whole pallet is never a loose grippable object")
assertEqual(ADS_Canisters.getTargetCanister(player), targetPallet, "normal targeting admits a stocked pallet")
g_currentMission.accessHandler.canPlayerAccess = function() return false end
assertEqual(ADS_Canisters.gripServer(player, targetPallet, nil), false, "server refuses unauthorized extraction")
assertEqual(targetPallet[SPEC].extractionPending, nil, "refused request does not reserve or load a part")
g_currentMission.accessHandler.canPlayerAccess = function() return true end
assertEqual(ADS_Canisters.gripServer(player, targetPallet, nil), true, "normal grip request routes to extraction")
assertEqual(targetPallet[SPEC].extractionPending, true, "routed request reserves the source pallet")

-- Empty part pallets use G and the same server event as barrel bases.
function getCollisionFilterMask() return 0xfe3ffb83 end
function getCollisionFilterGroup() return 0x10004 end
dofile("scripts/items/ADS_OilDispenser.lua")
VehiclePropertyState.SHOP_CONFIG = 2
MathUtil.vector2Length = function(x, z) return math.sqrt(x * x + z * z) end
local activePrompt, updateable
function g_currentMission:addUpdateable(value) updateable = value end
function g_currentMission:removeUpdateable(value)
    assertEqual(updateable, value, "removes the registered pallet scanner")
    updateable = nil
end
g_currentMission.activatableObjectsSystem = {
    addActivatable = function(_, value) activePrompt = value end,
    removeActivatable = function(_, value)
        assertEqual(activePrompt, value, "removes the active pallet prompt")
        activePrompt = nil
    end
}
g_i18n = { getText = function(_, key) return key end }
g_localPlayer = { getPosition = function() return 0, 0, 0 end }
local connection = { getIsServer = function() return false end }
g_currentMission.connectionsToPlayer = { [connection] = g_localPlayer }
local requestingFarm = 7
g_currentMission.userManager = { getUserByConnection = function()
    return { getId = function() return 42 end }
end }
g_farmManager = { getFarmByUserId = function() return { farmId = requestingFarm } end }
g_client = {}
local trolley = { rootNode = 9000, getFillUnitFillLevel = function()
    error("a part pallet must not be paired with a drum trolley")
end }
nodePositions[9000] = { 1, 0, 0 }
nodePositions[500] = { 1, 0, 0 }

-- Use the real event's writer, reader and server dispatch, including the client run path.
function Class(class) return { __index = class } end
Event = { new = function(mt) return setmetatable({}, mt) end }
function InitEventClass() end
dofile("scripts/events/ADS_OilDispenserEvent.lua")
local sentEvent, wire, wireIndex
function g_client:getServerConnection()
    return { sendEvent = function(_, event) sentEvent = event end }
end
function streamWriteUIntN(_, value, bits) wire[#wire + 1] = { value = value, bits = bits } end
function streamReadUIntN(_, bits)
    local token = wire[wireIndex]
    wireIndex = wireIndex + 1
    assertEqual(token.bits, bits, "pallet removal action keeps its bit width")
    return token.value
end
NetworkUtil = {
    writeNodeObject = function(_, value) wire[#wire + 1] = { object = value } end,
    readNodeObject = function()
        local token = wire[wireIndex]
        wireIndex = wireIndex + 1
        return token.object
    end
}

for _, targetId in ipairs({ "battery", "airFilter" }) do
    local carrier = makeVehicle(2, 2, true, targetId)
    carrier.propertyState = VehiclePropertyState.OWNED
    carrier.delete = function(self)
        self.isDeleted = true
        ADS_ConsumablePack.onDelete(self)
    end
    ADS_ConsumablePack.onLoadFinished(carrier)
    assertEqual(ADS_OilBarrels.pallets[carrier], true, "part pallet is registered before it empties")
    assertEqual(updateable, ADS_OilBarrels, "client scanner is registered")
    assertEqual(ADS_OilBarrels.findCandidate(), nil, "loaded part pallet has no removal prompt")
    assertEqual(ADS_OilBarrels.removePalletServer(carrier, connection), false, "server preserves remaining cargo")

    carrier[SPEC].remainingCount = 0
    carrier[SPEC].extractionPending = true
    assertEqual(ADS_OilBarrels.removePalletServer(carrier, connection), false, "pending extraction prevents removal")
    carrier[SPEC].extractionPending = nil
    ADS_OilBarrels.dispensers[trolley] = true
    local candidate, pairedTrolley, mode = ADS_OilBarrels.findCandidate()
    assertEqual(candidate, carrier, "empty part pallet is removable next to a trolley")
    assertEqual(pairedTrolley, nil, "part pallet is not paired with trolley")
    assertEqual(mode, ADS_OilBarrels.MODE_REMOVE, "uses existing removal action")
    ADS_OilBarrels.setCandidate(candidate, pairedTrolley, mode)
    assertEqual(activePrompt, nil, "empty part base never reserves R")
    assertEqual(ADS_OilBarrels.getHandoverActionText(g_localPlayer), "ads_barrel_pallet_remove_action", "G uses translated empty-pallet text")

    requestingFarm = 8
    assertEqual(ADS_OilBarrels.removePalletServer(carrier, connection), false, "server rejects another farm")
    requestingFarm = 7
    g_currentMission.accessHandler.canPlayerAccess = function() return false end
    assertEqual(ADS_OilBarrels.findCandidate(), nil, "inaccessible base has no prompt")
    assertEqual(ADS_OilBarrels.removePalletServer(carrier, connection), false, "server validates access")
    g_currentMission.accessHandler.canPlayerAccess = function() return true end
    nodePositions[500] = { 20, 0, 0 }
    assertEqual(ADS_OilBarrels.findCandidate(), nil, "distant base has no prompt")
    assertEqual(ADS_OilBarrels.removePalletServer(carrier, connection), false, "server validates player distance")
    nodePositions[500] = { 1, 0, 0 }

    g_server = nil
    sentEvent = nil
    ADS_OilBarrels.requestHandover(g_localPlayer)
    assertEqual(carrier.isDeleted, false, "client cannot delete the pallet locally")
    assertEqual(sentEvent.action, ADS_OilDispenserEvent.ACTION.PALLET_REMOVE, "client uses existing network action")
    assertEqual(sentEvent.pallet, carrier, "request identifies the part pallet")
    wire, wireIndex = {}, 1
    sentEvent:writeStream(1, connection)
    assertEqual(#wire, 2, "removal protocol remains action plus node object")
    g_server = {}
    ADS_OilDispenserEvent.emptyNew():readStream(1, connection)
    assertEqual(wireIndex, #wire + 1, "event reader consumes exactly writer data")
    assertEqual(carrier.isDeleted, true, "server event removes empty part pallet")
    assertEqual(ADS_OilBarrels.pallets[carrier], nil, "deleted base is unregistered")
    assertEqual(activePrompt, nil, "deleted base loses its R prompt")
    assertEqual(ADS_OilBarrels.removePalletServer(carrier, connection), false, "duplicate removal is harmless")
    ADS_OilBarrels.unregister(ADS_OilBarrels.dispensers, trolley)
    assertEqual(updateable, nil, "scanner stops after the last registered object")
end

for _, targetId in ipairs({ "battery", "airFilter" }) do
    local hostBase = makeVehicle(1, 0, true, targetId)
    hostBase.delete = function(self)
        self.isDeleted = true
        ADS_ConsumablePack.onDelete(self)
    end
    ADS_ConsumablePack.onLoadFinished(hostBase)
    local candidate, pairedTrolley, mode = ADS_OilBarrels.findCandidate()
    ADS_OilBarrels.setCandidate(candidate, pairedTrolley, mode)
    ADS_OilBarrels.requestHandover(g_localPlayer)
    assertEqual(hostBase.isDeleted, true, "host G action removes empty part base directly")
    assertEqual(activePrompt, nil, "host removal clears the prompt")
end

local loosePart = makeVehicle(1, 0, false)
ADS_ConsumablePack.onLoadFinished(loosePart)
assertEqual(ADS_OilBarrels.pallets[loosePart], true, "loose parts remain registered for G sales")
assertEqual(ADS_OilBarrels.removePalletServer(loosePart, connection), false, "server cannot remove a loose part as a pallet")
local preview = makeVehicle(1, 0, true)
preview.propertyState = VehiclePropertyState.SHOP_CONFIG
ADS_ConsumablePack.onLoadFinished(preview)
assertEqual(ADS_OilBarrels.pallets[preview], nil, "shop preview is not registered")
local savedBase = loadVehicle("battery", { [saveKey .. "#remainingCount"] = 0 })
ADS_ConsumablePack.onLoadFinished(savedBase)
assertEqual(ADS_OilBarrels.findCandidate(), savedBase, "empty base loaded from savegame is removable")
ADS_ConsumablePack.onDelete(savedBase)

local drumBase = {
    rootNode = 9001,
    [ADS_OilBarrels.PALLET_SPEC] = {},
    getFillUnitFillLevel = function(self) return self.liters end,
    getOwnerFarmId = function() return 7 end,
    delete = function(self) self.isDeleted = true end,
    liters = 200
}
nodePositions[9001] = { 1, 0, 0 }
ADS_OilBarrels.register(ADS_OilBarrels.pallets, drumBase)
assertEqual(ADS_OilBarrels.removePalletServer(drumBase, connection), false, "loaded barrel pallet stays intact")
drumBase.liters = 0
assertEqual(ADS_OilBarrels.findCandidate(), drumBase, "empty barrel removal prompt is preserved")
assertEqual(ADS_OilBarrels.removePalletServer(drumBase, connection), true, "empty barrel removal still works")
ADS_OilBarrels.unregister(ADS_OilBarrels.pallets, drumBase)

-- Condition visuals use the saved/networked filter state on independent
-- shape instances, including a proxy that resolves before a state update.
streamWriteUIntN, streamReadUIntN = writePartCount, readPartCount
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/items/ADS_SparePartsBox.lua")
local visualSettings = ADS_Config.CONSUMABLE_PACK.AIR_FILTER_VISUALS
local visualChildren, visualNames, shaderValues = {}, {}, {}
local bodyMaps, mapWrites = {}, 0
local resealedMap = "images/textures/airFilterBox/airFilterBox_resealed_diffuse.dds"
function getMaterial(node) return bodyMaps[node] or "factory" end
function setMaterial(node, material) bodyMaps[node] = material end
function setMaterialDiffuseMapFromFile(material, path, wrap, srgb, shared)
    assertEqual(shared, false, "carton material stays local")
    mapWrites = mapWrites + 1
    return path
end
local visualNode = 100000
local shaderWrites, shaderProbes = 0, 0
local function newVisualNode(name, children, shader)
    visualNode = visualNode + 1
    visualNames[visualNode], visualChildren[visualNode] = name, children or {}
    if shader then shaderValues[visualNode] = {} end
    return visualNode
end
function getHasClassId(node) return shaderValues[node] ~= nil end
function getHasShaderParameter(node)
    shaderProbes = shaderProbes + 1
    return shaderValues[node] ~= nil
end
function getNumOfChildren(node)
    return #(visualChildren[node] or {})
end
function getChildAt(node, index) return visualChildren[node][index + 1] end
function getName(node) return visualNames[node] end
function setShaderParameter(node, name, x, y, z, w, shared)
    assertEqual(shared, false, "condition parameter stays local to its shape")
    shaderValues[node][name] = { x, y, z, w }
    shaderWrites = shaderWrites + 1
end
I3DUtil = { indexToObject = function(_, name, mappings) return mappings[name] end }

local function visualGrade(name)
    local body = newVisualNode(name .. "_vis", nil, true)
    local label = newVisualNode(name .. "_label_original", nil, true)
    local labels = newVisualNode(name .. "_labels", { label })
    local root = newVisualNode(name, { labels, body })
    return root, labels, body, label
end
local function visualVehicle(clogging, targetId)
    local vehicle = makeVehicle(1, 1, false, targetId or "airFilter")
    vehicle.isClient = true
    vehicle[SPEC].state.clogging = clogging
    vehicle[SPEC].state.permanentClogging = 0
    for _, grade in ipairs(vehicle[SPEC].grades) do
        grade.single, grade.singleLabels, grade.testBody, grade.testLabel = visualGrade(grade.name)
        local root, labels, body = visualGrade(grade.name .. "_slot")
        grade.slots[1].node, grade.slots[1].labels, grade.slots[1].testBody = root, labels, body
    end
    return vehicle
end
local function dirt(node)
    return shaderValues[node].scratches_dirt_snow_wetness[2]
end
local cleanFilter = visualVehicle(0)
ADS_ConsumablePack.applyConfiguration(cleanFilter)
local cleanBody = cleanFilter[SPEC].grades[1].testBody
assertEqual(dirt(cleanBody), 0, "new filters start clean")
assertEqual(mapWrites, 0, "shop stock keeps the authored material")

local usedFilter = visualVehicle(0.5)
ADS_ConsumablePack.applyConfiguration(usedFilter)
local usedGrade = usedFilter[SPEC].grades[1]
local mediumDirt = dirt(usedGrade.testBody)
assertEqual(bodyMaps[usedGrade.testBody], resealedMap, "used boxed filter has replacement tape")
assertEqual(bodyMaps[usedGrade.testLabel], nil, "seal never replaces the product label")
assertEqual(bodyMaps[usedGrade.slots[1].testBody], nil, "seal never replaces pallet materials")
assertEqual(bodyMaps[cleanBody], nil, "new filters keep factory tape beside used ones")
local initialWrites = mapWrites
assert(mediumDirt > 0 and mediumDirt < visualSettings.DIRT_SCALE, "partial clogging has intermediate dirt")
assertEqual(dirt(usedGrade.testLabel), mediumDirt * visualSettings.LABEL_DIRT_SCALE, "labels retain readability")
assertEqual(dirt(usedGrade.slots[1].testBody), mediumDirt, "pallet slot materials use the same rule")
assertEqual(dirt(cleanBody), 0, "used filter does not dirty another item's shared material")
local writesBefore, probesBefore = shaderWrites, shaderProbes
ADS_ConsumablePack.applyConfiguration(usedFilter)
assertEqual(shaderWrites, writesBefore, "unchanged condition does not rewrite shader parameters")
assertEqual(shaderProbes, probesBefore, "cached visuals avoid rediscovering shader nodes")
assertEqual(mapWrites, initialWrites, "unchanged seal needs no material allocation")

local handSpecKey = "spec_FS25_AdvancedDamageSystem.adsCanisterHandTool"
local proxy = { isClient = true, components = {}, i3dMappings = {}, [handSpecKey] = { vehicle = usedFilter } }
local handBodies = {}
for _, grade in ipairs(usedFilter[SPEC].grades) do
    local root, labels, body = visualGrade("hand_" .. grade.name)
    proxy.i3dMappings["grade_" .. grade.name] = root
    proxy.i3dMappings["grade_" .. grade.name .. "_labels"] = labels
    handBodies[grade.name] = body
end
ADS_ConsumablePack.applyHandVisuals(proxy, usedFilter)
assertEqual(bodyMaps[handBodies.S], resealedMap, "boxed hand visual has the matching seal")
assertEqual(dirt(handBodies.S), mediumDirt, "hand proxy matches the ground box")
assertEqual(ADS_ConsumablePack.setPartState(usedFilter, { clogging = 1 }), true, "server applies used filter state")
assertEqual(dirt(usedGrade.testBody), visualSettings.DIRT_SCALE, "fully clogged filter reaches configured maximum")
assertEqual(dirt(handBodies.S), dirt(usedGrade.testBody), "state event also refreshes the held proxy")
assertEqual(usedFilter.dirtyRaised, true, "condition changes still synchronize the original state")

stream, readIndex = {}, 1
ADS_ConsumablePack.onWriteStream(cleanFilter, 1, nil)
assertEqual(#stream, 3, "filter stream carries count, current and permanent clogging")
ADS_ConsumablePack.onReadStream(usedFilter, 1, nil)
assertEqual(dirt(usedGrade.testBody), 0, "received state immediately updates ground visual")
assertEqual(dirt(handBodies.S), 0, "late received state immediately updates hand visual")
assertEqual(bodyMaps[handBodies.S], "images/textures/airFilterBox/airFilterBox_diffuse.dds", "hand restores new carton")
assertEqual(bodyMaps[usedGrade.testBody], bodyMaps[handBodies.S], "world restores the same factory material")
assertEqual(readIndex, #stream + 1, "filter stream reader consumes exactly the writer's fields")

ADS_ConsumablePack.setPartState(cleanFilter, { clogging = 0.35 })
stream, readIndex = {}, 1
ADS_ConsumablePack.onWriteUpdateStream(cleanFilter, 1, clientConnection, 16)
ADS_ConsumablePack.onReadUpdateStream(usedFilter, 1, 0, serverConnection)
assertEqual(#stream, 4, "dirty update carries flag, count, current and permanent clogging")
assertEqual(dirt(usedGrade.testBody), dirt(cleanBody), "received dirty update refreshes the box")
assertEqual(dirt(handBodies.S), dirt(cleanBody), "received dirty update refreshes the proxy")
assertEqual(bodyMaps[handBodies.S], resealedMap, "network update restores the used seal")
assertEqual(readIndex, #stream + 1, "visual update preserves read/write symmetry")

usedFilter.isServer = false
writesBefore = shaderWrites
assertEqual(ADS_ConsumablePack.setPartState(usedFilter, { clogging = 1 }), false, "client cannot change filter state")
assertEqual(shaderWrites, writesBefore, "rejected client mutation leaves visuals unchanged")
local dedicatedFilter = visualVehicle(1)
dedicatedFilter.isClient = false
ADS_ConsumablePack.applyConfiguration(dedicatedFilter)
assertEqual(dedicatedFilter[SPEC].conditionVisuals, nil, "dedicated server does not scan render nodes")
do
    local bare = visualVehicle(0.9)
    bare[SPEC].palletNode = nil
    ADS_ConsumablePack.applyConfiguration(bare)
    assertEqual(bodyMaps[bare[SPEC].grades[1].testBody], nil, "bare filter keeps pleated paper at full wear")
    local headless = visualVehicle(0.65)
    g_isDedicatedServer = true
    ADS_ConsumablePack.applyConfiguration(headless)
    g_isDedicatedServer = nil
    assertEqual(headless[SPEC].conditionVisuals, nil, "headless client has no carton visuals")
end
do
    local battery = visualVehicle(1, "battery")
    battery[SPEC].state.health = 1
    local grade = battery[SPEC].grades[1]
    local batteryProxy = { isClient = true, components = {}, i3dMappings = {}, [handSpecKey] = { vehicle = battery } }
    local hand, handLabels, handBody = visualGrade("hand_battery_S")
    batteryProxy.i3dMappings.grade_S, batteryProxy.i3dMappings.grade_S_labels = hand, handLabels
    ADS_ConsumablePack.applyConfiguration(battery)
    ADS_ConsumablePack.applyHandVisuals(batteryProxy, battery)
    assertEqual(dirt(grade.testBody), 0, "a new battery starts clean even when unrelated filter state is present")
    local function oxidation(node) return shaderValues[node].scratches_dirt_snow_wetness[1] end
    assertEqual(oxidation(grade.testBody), 0, "new battery terminals are clean")
    assertEqual(ADS_ConsumablePack.setPartState(battery, { health = 0.4, soc = 0.2 }), true, "used battery state applies")
    assert(dirt(grade.testBody) > 0, "battery health drives visible dirt")
    assert(oxidation(grade.testBody) > 0, "battery health drives terminal deposits")
    assertEqual(dirt(handBody), dirt(grade.testBody), "held battery matches the ground model")
    assertEqual(oxidation(handBody), oxidation(grade.testBody), "held battery keeps terminal deposits")
    assertEqual(dirt(grade.slots[1].testBody), dirt(grade.testBody), "pallet models also receive battery dirt")
    assertEqual(oxidation(grade.testLabel), 0, "battery label does not receive terminal deposits")
    assertEqual(bodyMaps[grade.testBody], nil, "batteries never receive carton tape")
    writesBefore = shaderWrites
    ADS_ConsumablePack.setPartState(battery, { soc = 1 })
    assertEqual(shaderWrites, writesBefore, "charging does not change battery appearance")
end

-- Cleaning refreshes condition visuals and preserves both saved/networked scales.
local cleaningFilter = visualVehicle(0.8)
ADS_ConsumablePack.applyConfiguration(cleaningFilter)
cleaningFilter[SPEC].state.permanentClogging = 0.2
local dirtyBeforeCleaning = dirt(cleaningFilter[SPEC].grades[1].testBody)
assertEqual(ADS_ConsumablePack.cleanAirFilterServer(cleaningFilter, 2000), true, "loose filter can be cleaned")
assert(dirt(cleaningFilter[SPEC].grades[1].testBody) < dirtyBeforeCleaning, "cleaning reduces visible shader dirt")
assertEqual(cleaningFilter[SPEC].state.permanentClogging, 0.2, "cleaning leaves the permanent floor unchanged")
local savedCleaning = {}
ADS_ConsumablePack.saveToXMLFile(cleaningFilter, {
    setValue = function(_, key, value) savedCleaning[key] = value end
}, saveKey)
local loadedCleaning = loadVehicle("airFilter", savedCleaning, {isServer = true, isPallet = false})
assertEqual(loadedCleaning[SPEC].state.clogging, cleaningFilter[SPEC].state.clogging, "cleaned state survives save/load")
assertEqual(loadedCleaning[SPEC].state.permanentClogging, 0.2, "saved cleaned filter retains permanent floor")
stream, readIndex = {}, 1
ADS_ConsumablePack.onWriteUpdateStream(cleaningFilter, 1, clientConnection, 16)
ADS_ConsumablePack.onReadUpdateStream(cleanFilter, 1, 0, serverConnection)
assertEqual(cleanFilter[SPEC].state.clogging, cleaningFilter[SPEC].state.clogging, "cleaned state reaches clients")
assertEqual(cleanFilter[SPEC].state.permanentClogging, 0.2, "cleaned update keeps permanent floor")
assertEqual(readIndex, #stream + 1, "cleaning preserves stream symmetry")

usedFilter.isServer = true
visualSettings.ENABLED = false
ADS_ConsumablePack.setPartState(usedFilter, { clogging = 1 })
assertEqual(dirt(usedGrade.testBody), 0, "disabled effect remains clean")
assertEqual(dirt(handBodies.S), 0, "disabled effect also leaves proxy clean")
assertEqual(usedFilter[SPEC].state.clogging, 1, "visual toggle does not change gameplay state")

-- Loose parts report New/Used status and condition without revealing exact percentages.
do
    local function findInfoValue(lines, titleKey)
        for _, line in ipairs(lines) do
            if line.title == titleKey then return line.value end
        end
        return nil
    end

    local newBattery = makeVehicle(2, 1, false, "battery")
    newBattery.configFileName = "objects/battery/battery.xml"
    newBattery[SPEC].state = { health = 1.0, soc = 0.9 }
    assertEqual(ADS_ConsumablePack.isUsed(newBattery), false, "100% loose battery is new")
    assertEqual(ADS_ConsumablePack.getPartCondition(newBattery), 1.0, "new battery condition is 1.0")
    local newBatteryState = ADS_ConsumablePack.getPartState(newBattery)
    assertEqual(newBatteryState.isUsed, false, "getPartState exposes new status")
    local newBatteryLines = ADS_ConsumablePack.getInfoLines(newBattery)
    assertEqual(findInfoValue(newBatteryLines, "ads_part_info_status"), "ads_wrench_part_new",
        "new battery info panel shows New status")
    assertEqual(findInfoValue(newBatteryLines, "ads_part_info_condition"), "ads_inspection_status_serviceable",
        "new battery keeps pre-shift visual condition text")

    local usedBattery = makeVehicle(2, 1, false, "battery")
    usedBattery.configFileName = "objects/battery/battery.xml"
    usedBattery[SPEC].state = { health = 0.80, soc = 0.7 }
    assertEqual(ADS_ConsumablePack.isUsed(usedBattery), true, "worn loose battery is used even when serviceable")
    assertEqual(ADS_ConsumablePack.getPartCondition(usedBattery), 0.80, "used battery condition matches health")
    local usedBatteryLines = ADS_ConsumablePack.getInfoLines(usedBattery)
    assertEqual(findInfoValue(usedBatteryLines, "ads_part_info_status"), "ads_wrench_part_used",
        "used battery info panel shows Used status")
    assertEqual(findInfoValue(usedBatteryLines, "ads_part_info_condition"), "ads_inspection_status_serviceable",
        "used serviceable battery keeps pre-shift visual condition text")

    local newAirFilter = makeVehicle(2, 1, false, "airFilter")
    newAirFilter.configFileName = "objects/airFilterBox/airFilterBox.xml"
    newAirFilter[SPEC].state = { clogging = 0, permanentClogging = 0 }
    assertEqual(ADS_ConsumablePack.isUsed(newAirFilter), false, "new boxed air filter is new")
    local newFilterLines = ADS_ConsumablePack.getInfoLines(newAirFilter)
    assertEqual(findInfoValue(newFilterLines, "ads_part_info_status"), "ads_wrench_part_new",
        "new boxed air filter info panel shows New status")

    local removedAirFilter = makeVehicle(2, 1, false, "airFilter")
    removedAirFilter.configFileName = "objects/airFilter/airFilter.xml"
    removedAirFilter[SPEC].state = { clogging = 0, permanentClogging = 0 }
    assertEqual(ADS_ConsumablePack.isUsed(removedAirFilter), true, "bare removed air filter is used even when clean")
    local removedFilterLines = ADS_ConsumablePack.getInfoLines(removedAirFilter)
    assertEqual(findInfoValue(removedFilterLines, "ads_part_info_status"), "ads_wrench_part_used",
        "bare removed air filter info panel shows Used status")
    assertEqual(findInfoValue(removedFilterLines, "ads_part_info_clogging"), "ads_inspection_status_clean",
        "clean removed air filter keeps pre-shift clogging wording")

    local batteryPallet = makeVehicle(2, 4, true, "battery")
    batteryPallet[SPEC].state = { health = 1.0, soc = 0.9 }
    assertEqual(ADS_ConsumablePack.isUsed(batteryPallet), false, "pallet is not marked used")
    assertEqual(#ADS_ConsumablePack.getInfoLines(batteryPallet), 0, "pallet returns no loose-part info lines")
end

-- New loose graded part delivery: spawn spec lookup, rotY placement, and callback on OK/error.
do
    local prevServer = g_server
    local prevLoadingData = VehicleLoadingData
    local prevLogging = Logging
    local prevCanisters = ADS_Canisters
    g_server = {}
    ADS_Canisters = {
        GRADE_BY_DESIGN_CONFIG = { "S", "M", "L" },
        QUALITY_BY_FILL_UNIT_CONFIG = { "LIZARD", "ORIGINAL", "PREMIUM" }
    }
    local lastLoading
    VehicleLoadingData = {
        new = function()
            lastLoading = { custom = {} }
            function lastLoading:setFilename(f) self.filename = f end
            function lastLoading:setConfigurations(c) self.configurations = c end
            function lastLoading:setCustomParameter(k, v) self.custom[k] = v end
            function lastLoading:setPosition(x, y, z) self.position = { x, y, z } end
            function lastLoading:setRotation(rx, ry, rz) self.rotation = { rx, ry, rz } end
            function lastLoading:setPropertyState(s) self.propertyState = s end
            function lastLoading:setOwnerFarmId(id) self.ownerFarmId = id end
            function lastLoading:load(cb, target, args) self.callback, self.target, self.arguments = cb, target, args end
            return lastLoading
        end
    }
    Logging = { warning = function() end }

    local specFile, specCfg = ADS_ConsumablePack.getNewPartSpawnSpec("battery", "L", "PREMIUM")
    assertEqual(specFile, "objects/battery/battery.xml", "getNewPartSpawnSpec resolves battery XML")
    assertEqual(specCfg.design, 3, "getNewPartSpawnSpec maps grade L")
    assertEqual(specCfg.design2, 3, "getNewPartSpawnSpec maps quality PREMIUM")
    assertEqual(specCfg.multipleItemPurchaseAmount, 1, "getNewPartSpawnSpec uses single-part amount config")
    local filterFile, filterCfg = ADS_ConsumablePack.getNewPartSpawnSpec("airFilter", "S", "LIZARD")
    assertEqual(filterFile, "objects/airFilterBox/airFilterBox.xml", "getNewPartSpawnSpec resolves airFilter XML")
    assertEqual(ADS_ConsumablePack.getNewPartSpawnSpec("airFilter", "S", "LIZARD", true),
        "objects/airFilter/airFilter.xml", "used stock returns without a new box")
    assertEqual(filterCfg.design, 1, "getNewPartSpawnSpec maps airFilter grade S")
    assertEqual(filterCfg.design2, 1, "getNewPartSpawnSpec maps airFilter quality LIZARD")
    assertEqual(filterCfg.multipleItemPurchaseAmount, 1, "airFilter uses single-part amount config")
    assertEqual(ADS_ConsumablePack.getNewPartSpawnSpec("unknown", "L", "PREMIUM"), nil, "unknown key returns nil")

    local callbackResult = "unset"
    local started = ADS_ConsumablePack.spawnNewPartServer("battery", "L", "PREMIUM", {
        farmId = 1,
        cost = 380,
        position = { 4, 5, 6, 1.2 },
        callback = function(part) callbackResult = part end
    })
    assertEqual(started, true, "spawnNewPartServer starts load")
    assertEqual(lastLoading.rotation[2], 1.2, "spawnNewPartServer applies rotY from position[4]")
    local failedObj = { isDeleted = false, delete = function(self) self.isDeleted = true end }
    lastLoading.callback(lastLoading.target, { failedObj }, VehicleLoadingState.ERROR, lastLoading.arguments)
    assertEqual(failedObj.isDeleted, true, "partially loaded part deleted on error")
    assertEqual(callbackResult, nil, "callback receives nil on load error")

    local okObj = { isDeleted = false, delete = function(self) self.isDeleted = true end }
    ADS_ConsumablePack.spawnNewPartServer("battery", "M", "ORIGINAL", {
        farmId = 1,
        position = { 1, 2, 3 },
        callback = function(part) callbackResult = part end
    })
    lastLoading.callback(lastLoading.target, { okObj }, VehicleLoadingState.OK, lastLoading.arguments)
    assertEqual(callbackResult, okObj, "callback receives loaded part on OK")

    g_server = prevServer
    VehicleLoadingData = prevLoadingData
    Logging = prevLogging
    ADS_Canisters = prevCanisters
end

-- Loose batteries use the same stored state through lockers, a hand proxy,
-- native storage snapshots, the charger, and the vehicle streams.
do
    dofile("scripts/core/ADS_Electrical.lua")
    local exposure, clockReads = nil, 0
    ADS_Electrical.getStorageExposure = function()
        clockReads = clockReads + 1
        return exposure
    end
    ADS_Electrical.getExposedBatterySoc = function(soc, health, elapsedExposure)
        return math.max(0, soc - elapsedExposure * (2 - health))
    end
    local function expectSoc(vehicle, expected, message)
        local soc = ADS_ConsumablePack.getPartState(vehicle).soc
        assert(math.abs(soc - expected) < 1e-8, message .. ": " .. tostring(soc))
    end
    local function loadLooseBattery(saved)
        local battery = loadVehicle("battery", saved or {}, {isServer = true, isPallet = false})
        ADS_ConsumablePack.onLoadFinished(battery)
        return battery
    end
    local function saveBattery(battery)
        local saved = {}
        ADS_ConsumablePack.saveToXMLFile(battery, {
            setValue = function(_, key, value) saved[key] = value end
        }, saveKey)
        return saved
    end

    local exposureKey = saveKey .. "#batteryStorageExposure"
    assert(registered["vehicles.vehicle(?).FS25_AdvancedDamageSystem.adsConsumablePack#batteryStorageExposure"])
    local battery = loadLooseBattery({[saveKey .. "#soc"] = 0.8, [saveKey .. "#health"] = 0.75})
    assertEqual(saveBattery(battery)[exposureKey], nil, "missing clock leaves the legacy baseline unset")
    exposure = 0.4
    expectSoc(battery, 0.8, "legacy battery adopts the first available stamp")
    exposure = 0.4005
    expectSoc(battery, 0.799375, "a server read settles small losses exactly")
    assertEqual(battery.dirtyRaised, nil, "sub-threshold loss does not trigger replication")
    exposure = 0.401
    expectSoc(battery, 0.79875, "successive reads accumulate sub-threshold losses")
    assertEqual(battery.dirtyRaised, true, "accumulated loss triggers replication")
    expectSoc(battery, 0.79875, "multiple reads at the same clock do not repeat losses")

    local isParked = ADS_Canisters.isParked
    ADS_Canisters.isParked = function(item) return item.testParked end
    battery.testParked = true
    exposure = 0.441
    local readsBefore = clockReads
    local interval = ADS_Config.ELECTRICAL.LOOSE_BATTERY_STORAGE_UPDATE_INTERVAL_MS or 5000
    ADS_ConsumablePack.updateStoredBatteries(interval - 1)
    assertEqual(clockReads, readsBefore, "the periodic update does not poll each frame")
    ADS_ConsumablePack.updateStoredBatteries(1)
    assertEqual(clockReads, readsBefore + 1, "the periodic update samples a shared clock")
    assert(math.abs(battery[SPEC].state.soc - 0.74875) < 1e-8, "parked battery loses charge in the locker or grip")
    assertEqual(ADS_ConsumablePack.getBatteryChargingState(battery), nil, "parked battery cannot take clamps")
    battery.testParked = false
    ADS_Canisters.isParked = isParked

    local chargedAt = 0.461
    exposure = chargedAt
    for _, grade in ipairs(battery[SPEC].grades) do grade.chargerClamps = false end
    ADS_ConsumablePack.setChargerSource(battery, {})
    expectSoc(battery, 0.72375, "attaching clamps settles earlier self-discharge")
    assertEqual(ADS_ConsumablePack.setBatteryChargeServer(battery, 0.85), true, "charger writes current SOC")
    exposure = 0.5
    ADS_ConsumablePack.setChargerSource(battery, nil)
    expectSoc(battery, 0.85, "disconnecting clamps retains the attained charge")

    exposure = 0.54
    local saved = saveBattery(battery)
    assertEqual(saved[exposureKey], exposure, "save and storage snapshot retain the exposure stamp")
    assert(math.abs(saved[saveKey .. "#soc"] - 0.8) < 1e-8, "save settles elapsed loss")
    ADS_ConsumablePack.onDelete(battery)
    local reloaded = loadLooseBattery(saved)
    expectSoc(reloaded, 0.8, "same-time reload does not discharge again")
    ADS_ConsumablePack.onDelete(reloaded)

    local objectStorage = ADS_ObjectStorage
    local shelfDisplay = true
    ADS_ObjectStorage = {
        getSavegame = function(vehicle, save)
            vehicle.testDisplay = shelfDisplay
            vehicle.adsObjectStorageSavegame = save
            return save
        end,
        isDisplayCopy = function(vehicle) return vehicle.testDisplay end
    }
    exposure = 0.58
    local display = loadLooseBattery(saved)
    expectSoc(display, 0.8, "shelf display never changes the snapshot charge")
    shelfDisplay = false
    local withdrawn = loadLooseBattery(saved)
    expectSoc(withdrawn, 0.75, "withdrawn battery settles exposure while stored as a snapshot")
    local legacyShelf = loadLooseBattery({[saveKey .. "#soc"] = 1, [saveKey .. "#health"] = 1})
    expectSoc(legacyShelf, 0.42, "pre-upgrade snapshot uses exposure since feature introduction")
    ADS_ObjectStorage = objectStorage

    local previewBattery = makeVehicle(2, 1, false, "battery")
    previewBattery.propertyState = VehiclePropertyState.SHOP_CONFIG
    ADS_ConsumablePack.onLoadFinished(previewBattery)
    local pallet = makeVehicle(2, 1, true, "battery")
    ADS_ConsumablePack.onLoadFinished(pallet)
    exposure = 0.6
    ADS_ConsumablePack.updateStoredBatteries(interval)
    expectSoc(previewBattery, 0.8, "shop preview charge stays unchanged")
    expectSoc(pallet, 0.8, "pallet charge stays unchanged even with one part left")

    local peer = makeVehicle(2, 1, false, "battery")
    peer.isServer = false
    stream, readIndex = {}, 1
    ADS_ConsumablePack.onWriteStream(withdrawn, 1, clientConnection)
    ADS_ConsumablePack.onReadStream(peer, 1, serverConnection)
    expectSoc(peer, 0.725, "joining client receives settled charge")
    assertEqual(#stream, 3, "initial stream layout remains count, health and charge")
    exposure = 0.62
    expectSoc(peer, 0.725, "clients do not apply their own storage loss")
    ADS_ConsumablePack.updateStoredBatteries(interval)
    stream, readIndex = {}, 1
    ADS_ConsumablePack.onWriteUpdateStream(withdrawn, 1, clientConnection, 16)
    ADS_ConsumablePack.onReadUpdateStream(peer, 1, 0, serverConnection)
    expectSoc(peer, 0.7, "remote client receives changed charge")
    assertEqual(readIndex, #stream + 1, "charge update preserves stream symmetry")

    ADS_ServiceMaterial.consumeCost = function() return 55 end
    ADS_ServiceMaterial.setCost = function(part, cost) part.cost = cost end
    withdrawn.delete = function(self) self.isDeleted = true end
    exposure = 0.66
    local issued, cost = ADS_ConsumablePack.takePartServer(withdrawn)
    assert(withdrawn.isDeleted and issued.sourceFarmId == 7 and cost == 55)
    assertEqual(issued.batteryStorageExposure, exposure, "stock issue starts at settled exposure")
    assert(math.abs(issued.soc - 0.65) < 1e-8, "stock issue includes loss until withdrawal")
    local restored = loadLooseBattery()
    assert(ADS_ConsumablePack.setPartState(restored, issued, cost))
    expectSoc(restored, 0.65, "returned battery retains its charge")
    assertEqual(restored.cost, 55, "uninstalled stock retains cost")
    ADS_ConsumablePack.setPartState(restored, issued)
    assertEqual(restored.cost, 0, "a dismantled part is still expensed")

    -- Real calendar, self-discharge curve and wear multiplier. Unlike
    -- charging, moving a battery must not reprice its previous interval.
    dofile("scripts/core/ADS_Electrical.lua")
    local month, samples = 0, 0
    AdvancedDamageSystem.getStorageCalendarTime = function() return month end
    g_currentMission = {environment = {weather = {getCurrentTemperature = function() return -20 end}}}
    ADS_RoomHeating = {active = true, getStorageTemperature = function(x, y, z)
        samples = samples + 1
        if x == 10 and y == 2 and z == 30 then return 20 end
    end}
    function entityExists(id) return nodePositions[id] ~= nil end
    nodePositions[500] = {10, 2, 30}
    local indoor = loadLooseBattery({[saveKey .. "#soc"] = 1})
    local outdoor = loadVehicle("battery", {[saveKey .. "#soc"] = 1}, {isServer = true, isPallet = false})
    outdoor.rootNode, nodePositions[501] = 501, {11, 2, 30}
    ADS_ConsumablePack.onLoadFinished(outdoor)
    month = 1
    local before = samples
    ADS_ConsumablePack.updateStoredBatteries(interval - 1)
    assertEqual(samples, before, "no frame-by-frame position lookup")
    ADS_ConsumablePack.updateStoredBatteries(1)
    expectSoc(indoor, 0.97, "one warm month on a shelf")
    expectSoc(outdoor, 0.995, "outdoor history at -20 C is unchanged")
    nodePositions[500] = {11, 2, 30}
    month = 1.5
    expectSoc(indoor, 0.97 ^ 1.5, "moving outside preserves time spent inside")
    month = 2
    local moved = 0.97 ^ 1.5 * 0.995 ^ 0.5
    expectSoc(indoor, moved, "time outside uses the previous weather sample")
    local locker = {rootNode = 502}
    nodePositions[502] = {10, 2, 30}
    ADS_Canisters.isParked = function(item) return item == indoor end
    ADS_VehicleToolBox = {getStoredContainer = function() return locker end}
    expectSoc(indoor, moved, "placing in a locker takes no charge")
    month = 2.5
    ADS_Electrical.getStorageExposure()
    ADS_Config.ELECTRICAL.STORAGE_DISCHARGE_FACTOR = 0
    month = 3
    ADS_Electrical.getStorageExposure()
    ADS_Config.ELECTRICAL.STORAGE_DISCHARGE_FACTOR = 1
    local stored = moved * 0.97 ^ 0.5
    expectSoc(indoor, stored, "use the locker location and exclude the disabled half-month")
    ADS_Canisters.isParked = isParked
    nodePositions[500] = {10, 2, 30}
    for _, grade in ipairs(indoor[SPEC].grades) do grade.chargerClamps = false end
    ADS_ConsumablePack.setChargerSource(indoor, {})
    month = 4
    ADS_ConsumablePack.setChargerSource(indoor, nil)
    expectSoc(indoor, stored, "no storage loss during charging")
    month = 5
    local warmSave = saveBattery(indoor)
    local warmReload = loadLooseBattery(warmSave)
    expectSoc(warmReload, stored * 0.97, "warm save settles once")
    month = 6
    expectSoc(warmReload, stored * 0.97 ^ 2, "warm storage continues after reload")
end

print("ADS_ConsumablePackRuntimeTest: PASS")

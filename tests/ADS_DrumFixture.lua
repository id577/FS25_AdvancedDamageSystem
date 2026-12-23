-- Shared world for the drum tests: real pallet, trolley, canister and cost code
-- on containers that follow the rules of the native FillUnit specialization.
-- Usage: local world = dofile("tests/ADS_DrumFixture.lua")
local world = {}

g_currentModName, g_currentModDirectory, g_server = "ADS_TEST", "/mod/", {}
VehiclePropertyState = {OWNED = 1, SHOP_CONFIG = 99}
FillType, ToolType = {UNKNOWN = 0}, {UNDEFINED = 0}
FillTypeManager = {SEND_NUM_BITS = 9}
AdvancedDamageSystem = {sanitizeNumber = function(value, fallback, minimum)
    return math.max(tonumber(value) or fallback, minimum or -math.huge)
end}
MathUtil = {vector2Length = function(x, z) return math.sqrt(x * x + z * z) end}
math.clamp = function(n, low, high) return math.max(low, math.min(n, high)) end
bit32 = {btest = function(mask, flag) return math.floor(mask / flag) % 2 == 1 end}
g_i18n = {getText = function(_, key) return key end}

-- Nodes are tables; the position is the owner's x coordinate.
function getNumOfChildren(node) return #node end
function getChildAt(node, index) return node[index + 1] end
function getName(node) return node.name end
function setVisibility(node, visible) node.visible = visible end
function getVisibility(node) return node.visible == true end
function getWorldTranslation(node) return type(node) == "table" and (node.x or 0) or 0, 0, 0 end
function localToWorld(node, x, y, z) return (node.x or 0) + x, y, z end
function createTransformGroup() return {} end
function link(parent, node) node.x = parent.x end
function setTranslation() end
function setRotation() end
function getCollisionFilterMask() return 255 end
function setCollisionFilterMask(node, mask) node.solid = mask ~= 0 end

dofile("scripts/ADS_Config.lua")
dofile("scripts/items/ADS_Canisters.lua")
dofile("scripts/items/ADS_OilDispenser.lua")
dofile("scripts/items/ADS_BarrelPallet.lua")
local B, C, O, S = ADS_BarrelPallet, ADS_Canisters, ADS_OilBarrels, ADS_ServiceMaterial
local MATERIAL_SPEC = "spec_ADS_TEST.adsServiceMaterial"
world.palletKey, world.trolleyKey = ".ADS_TEST.adsBarrelPallet", ".ADS_TEST.adsOilDispenser"

-- ==========================================================
--                         FILL TYPES
-- ==========================================================

local names, ids = {}, {}
for name in pairs(C.FLUIDS) do names[#names + 1] = name end
table.sort(names)
world.numFreshTypes = #names
names[#names + 1], names[#names + 2] = "ADS_USED_COOLANT", "ADS_USED_OIL"
for index, name in ipairs(names) do ids[name] = index end
world.names, world.ids = names, ids
g_fillTypeManager = {
    getFillTypeNameByIndex = function(_, index) return names[index] end,
    getFillTypeIndexByName = function(_, name) return ids[name] end,
    getFillTypeByIndex = function(_, index)
        return {massPerLiter = (names[index]:find("COOLANT") and 1.05 or 0.87) / 1000}
    end
}

-- ==========================================================
--                     STREAMS AND SAVEGAMES
-- ==========================================================

local function write(stream, value, kind)
    stream[#stream + 1] = {value, kind}
    return value
end
local function read(stream, kind)
    stream.cursor = (stream.cursor or 0) + 1
    local entry = stream[stream.cursor]
    assert(entry ~= nil and entry[2] == kind, "reader and writer disagree at field " .. stream.cursor)
    return entry[1]
end
function streamWriteBool(stream, value) return write(stream, value == true, "bool") end
function streamReadBool(stream) return read(stream, "bool") end
function streamWriteUIntN(stream, value, bits)
    assert(value >= 0 and value < 2 ^ bits, "value does not fit " .. bits .. " bits")
    return write(stream, value, bits)
end
function streamReadUIntN(stream, bits) return read(stream, bits) end
NetworkUtil = {
    writeNodeObjectId = function(stream, value) write(stream, value, "id") end,
    readNodeObjectId = function(stream) return read(stream, "id") end
}
world.toServer = {getIsServer = function() return true end}
world.toClient = {getIsServer = function() return false end}

--- An XML document: values by key, defaults as in the game's getValue.
function world.xml(values)
    local xml = values or {}
    function xml:getValue(key, default)
        if self[key] ~= nil then return self[key] end
        return default
    end
    function xml:setValue(key, value) self[key] = value end
    return xml
end

-- ==========================================================
--                         CONTAINERS
-- ==========================================================

ADS_VehicleToolBox = {
    loadState = function() end,
    saveState = function() end,
    isSlotOccupied = function(vehicle, index) return vehicle.pumps[index] ~= nil end,
    getSlots = function(vehicle) return vehicle.pumps end,
    removeStoredItemServer = function(pump)
        for index, mounted in pairs(pump.pallet.pumps) do
            if mounted == pump then pump.pallet.pumps[index] = nil end
        end
    end
}
ADS_DrumPump = {
    setOperator = function(_, socket, id) socket.operatorId = id end,
    forgetPallet = function() end
}
-- Records the handwritten text instead of cloning a label shape.
O.setTape = function(entry, _, visible, fillType)
    entry.tape = visible and (fillType ~= nil and names[fillType] or "EMPTY") or nil
end

local function container(units, isServer, onChanged)
    local vehicle = {
        isServer = isServer, isClient = true, customEnvironment = g_currentModName, rootNode = {x = 0},
        pumps = {}, dirty = 0, configurations = {}, propertyState = VehiclePropertyState.OWNED,
        spec_fillUnit = {fillUnits = units, fillTypeChangeThreshold = 0.05}, [MATERIAL_SPEC] = {remainingCost = 0, dirtyFlag = 1},
        getOwnerFarmId = function() return 1 end,
        getLastSpeed = function() return 0 end,
        getFullName = function() return "container" end,
        raiseActive = function() end,
        getNextDirtyFlag = function(self)
            self.lastFlag = (self.lastFlag or 1) * 2
            return self.lastFlag
        end,
        raiseDirtyFlags = function(self, flag) if not bit32.btest(self.dirty, flag) then self.dirty = self.dirty + flag end end
    }
    for _, unit in ipairs(units) do
        unit.fillLevel, unit.fillType = unit.fillLevel or 0, unit.fillType or FillType.UNKNOWN
    end
    function vehicle:getFillUnitByIndex(index) return units[index] end
    function vehicle:getFillUnitCapacity(index) return units[index].capacity end
    function vehicle:getFillUnitFillLevel(index) return units[index] ~= nil and units[index].fillLevel or nil end
    function vehicle:getFillUnitFillType(index) return units[index] ~= nil and units[index].fillType or nil end
    function vehicle:getFillUnitSupportsFillType(index, fillType) return units[index].supportedFillTypes[fillType] == true end
    function vehicle:addFillUnitFillLevel(farmId, index, delta, fillType)
        assert(farmId == 1, "native withdrawal needs the owner")
        if delta < 0 and self.refuseDebit then return 0 end
        local unit = units[index]
        if delta > 0 and not self:getFillUnitSupportsFillType(index, fillType) then return 0 end
        if delta > 0 and self.maxCredit ~= nil then delta = math.min(delta, self.maxCredit) end
        local before = unit.fillLevel
        if unit.fillType ~= fillType then
            if delta <= 0 then return 0 end
            if before > 0 then
                if before / unit.capacity > self.spec_fillUnit.fillTypeChangeThreshold then return 0 end
                self:addFillUnitFillLevel(farmId, index, -math.huge, unit.fillType)
                before = 0
            end
        end
        unit.fillLevel = math.clamp(before + delta, 0, unit.capacity)
        if unit.fillLevel < 0.00001 then unit.fillLevel = 0 end
        unit.fillType = unit.fillLevel > 0 and fillType or FillType.UNKNOWN
        local applied = unit.fillLevel - before
        if onChanged ~= nil then onChanged(self, index, delta, fillType, ToolType.UNDEFINED, nil, applied) end
        return applied
    end
    return vehicle
end

local function supported(withUsed)
    local types = {}
    for index = 1, withUsed and #names or world.numFreshTypes do types[index] = true end
    return types
end

local function drumNode(x)
    return {x = x or 0}, {
        {name = "barrel_drum_motor_oil"}, {name = "barrel_drum_coolant"}, {name = "barrel_drum_waste_paint"},
        {name = "barrel_label_motor_oil_original"}, {name = "barrel_label_coolant_original"}
    }
end

--- A loaded pallet. options: places (4), count (bought drums), fluid (name),
--- painted (purchased empty drums), loose (one drum without a pallet), isServer (true), savegame, spawnEmpty.
--- savegame.units = {[fill unit] = {name, liters}} is the native part of the save.
function world.pallet(options)
    options = options or {}
    local places, isServer = options.places or 4, options.isServer ~= false
    local units, xml, keys = {}, world.xml(), {}
    for index = 1, places do
        units[index] = {capacity = 200, supportedFillTypes = supported(options.painted)}
        if not options.painted and not options.loose then
            units[index].startFillLevel, units[index].startFillTypeIndex = 200, ids[options.fluid or "ADS_MOTOR_OIL_ORIGINAL"]
        end
        local key = "vehicle.adsBarrelPallet.barrel(" .. (index - 1) .. ")"
        keys[index] = key
        xml[key .. "#node"], xml[key .. "#labels"] = drumNode()
        xml[key .. "#collision"], xml[key .. "#tensionBeltNode"] = {solid = true}, {}
    end
    xml["vehicle.adsBarrelPallet#independentDrums"] = true
    xml["vehicle.adsBarrelPallet#paintedDrums"] = options.painted
    xml["vehicle.adsBarrelPallet#looseDrum"] = options.loose
    function xml:iterator() return ipairs(keys) end

    local vehicle = container(units, isServer, B.onFillUnitFillLevelChanged)
    vehicle.isClient = not options.painted -- material slots need the engine
    local nativeSupports = vehicle.getFillUnitSupportsFillType
    function vehicle:getFillUnitSupportsFillType(index, fillType)
        return B.getFillUnitSupportsFillType(self, nativeSupports, index, fillType)
    end
    vehicle.xmlFile, vehicle[O.PALLET_SPEC] = xml, {}
    vehicle.configurations.multipleItemPurchaseAmount = options.count
    vehicle.vehicleLoadingData = {getCustomParameter = function(_, name) return name == "spawnEmpty" and options.spawnEmpty or nil end}
    local savegame = options.savegame
    B.onLoad(vehicle, savegame)
    if isServer then
        if savegame ~= nil then
            for index, unit in pairs(savegame.units) do vehicle:addFillUnitFillLevel(1, index, unit[2], ids[unit[1]]) end
        elseif not options.spawnEmpty then
            for index, unit in ipairs(units) do
                if unit.startFillLevel ~= nil then vehicle:addFillUnitFillLevel(1, index, unit.startFillLevel, unit.startFillTypeIndex) end
            end
        end
    end
    vehicle[MATERIAL_SPEC].remainingCost = savegame ~= nil and savegame.cost or 0
    B.onPostLoad(vehicle, savegame)
    B.onLoadFinished(vehicle, savegame)
    return vehicle
end

--- Saves a pallet and returns the savegame that world.pallet loads.
function world.savePallet(vehicle)
    local savegame = {key = "vehicles.vehicle(0)", xmlFile = world.xml(), units = {}, cost = S.getCost(vehicle)}
    B.saveToXMLFile(vehicle, savegame.xmlFile, savegame.key .. world.palletKey)
    for index, unit in ipairs(vehicle.spec_fillUnit.fillUnits) do
        if unit.fillLevel > 0 then savegame.units[index] = {names[unit.fillType], unit.fillLevel} end
    end
    return savegame
end

--- A trolley, without a drum unless a fluid is given or drum describes an empty one.
function world.trolley(fluid, liters, drum)
    local node, labels = drumNode()
    local xml = world.xml({["vehicle.adsOilDispenser#barrelNode"] = node, ["vehicle.adsOilDispenser#labels"] = labels,
        ["vehicle.adsOilDispenser#collision"] = {solid = true}})
    local vehicle = container({{capacity = 200, supportedFillTypes = supported()}}, true, ADS_OilDispenser.onFillUnitFillLevelChanged)
    vehicle.isClient, vehicle.xmlFile, vehicle[O.DISPENSER_SPEC] = false, xml, {}
    ADS_OilDispenser.onLoad(vehicle)
    if fluid ~= nil then vehicle:addFillUnitFillLevel(1, 1, liters, ids[fluid]) end
    if drum ~= nil then
        local own = vehicle[O.DISPENSER_SPEC].drum
        own.present, own.taped, own.origin = true, drum.taped == true, ids[drum.origin]
    end
    ADS_OilDispenser.onLoadFinished(vehicle)
    return vehicle
end

--- A refillable canister with contents (nil: empty).
function world.canister(capacity, fluid, liters, factory)
    local unit = {capacity = capacity, startFillTypeIndex = ids[factory or fluid or "ADS_MOTOR_OIL_ORIGINAL"], supportedFillTypes = {}}
    local vehicle = container({unit}, true)
    vehicle.isClient, vehicle.typeName = false, "ADS_TEST.adsCanister"
    S.onLoad(vehicle)
    if fluid ~= nil then vehicle:addFillUnitFillLevel(1, 1, liters, ids[fluid]) end
    vehicle[MATERIAL_SPEC].canisterTapeReady = true
    return vehicle
end

-- ==========================================================
--                         ASSERTIONS
-- ==========================================================

function world.near(actual, expected, message)
    assert(actual ~= nil and math.abs(actual - expected) < 0.0001,
        (message or "value") .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end

--- Checks every place: false (vacant), "EMPTY", or "FLUID liters". A leading
--- "~" expects masking tape; without it the drum shows its printed label.
function world.expect(vehicle, ...)
    local spec = vehicle[O.PALLET_SPEC]
    for index, expected in ipairs({...}) do
        local drum, barrel, where = spec.drums[index], spec.barrels[index], "place " .. index
        assert(drum.present == (expected ~= false), where .. " occupancy")
        assert(barrel.node.visible == drum.present and barrel.collision.solid == drum.present, where .. " visual and collider")
        if expected then
            local tape, name, liters = expected:match("^(~?)(%S+)%s*(%S*)$")
            world.near(vehicle:getFillUnitFillLevel(index), tonumber(liters) or 0, where .. " litres")
            local contents = B.getDrumFillType(vehicle, index)
            assert((contents ~= nil and names[contents] or "EMPTY") == name, where .. " contents")
            assert(drum.taped == (tape == "~"), where .. " tape state")
            assert(barrel.tape == (drum.taped and name or nil), where .. " tape text " .. tostring(barrel.tape))
        end
    end
end

return world

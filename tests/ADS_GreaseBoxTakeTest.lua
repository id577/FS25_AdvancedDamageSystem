-- Exercise the two asynchronous loads through the normal firm-grip request.
g_currentModName, g_currentModDirectory = "ADS", "/mod/"
g_server = {}
g_i18n = { getText = function(_, key) return key == "ads_vehicle_toolbox_take" and "Take: %s" or key end }
VehiclePropertyState = { OWNED = 1, SHOP_CONFIG = 2 }
VehicleLoadingState = { OK = 1, ERROR = 2 }
HandToolLoadingState = { OK = 1, ERROR = 2 }
ToolType = { UNDEFINED = 0 }
HandToolHands = {}
ADS_Consumables = { GREASE_TYPES = { "LIZARD", "ORIGINAL", "PREMIUM" } }
function ADS_Consumables.getGreaseTierByFillType(fillType) return ADS_Consumables.GREASE_TYPES[fillType] end
function getWorldTranslation(node) return node, 0, 0 end
MathUtil = { vector3Length = function(x, y, z) return math.sqrt(x * x + y * y + z * z) end }

local access, targeted, parked, warning = true, nil, nil, nil
g_currentMission = {
    accessHandler = { canPlayerAccess = function() return access end },
    getNodeObject = function(_, node) return targeted ~= nil and targeted.rootNode == node and targeted or nil end,
    showBlinkingWarning = function(_, text) warning = text end
}
ADS_Workshop = { canUseServiceTools = function() return access end }
ADS_CanisterEvent = {
    broadcastParkState = function(item, state) if state then parked = item end end,
    sendFeedback = function() end
}

local vehicleLoad, toolLoad
local function makeLoader(assignCallback)
    return function()
        local data = {
            load = function(self, callback, target, arguments)
                assignCallback(self, function(result, state) callback(target, result, state, arguments) end)
            end
        }
        for _, key in ipairs({"Filename", "OwnerFarmId", "Configurations", "Position", "PropertyState",
            "IsSaved", "IsRegistered", "CanBeDropped"}) do
            data["set" .. key] = function(self, value) self[key] = value end
        end
        return data
    end
end
VehicleLoadingData = { new = makeLoader(function(data, done) vehicleLoad = {data = data, done = done} end) }
HandToolLoadingData = { new = makeLoader(function(data, done) toolLoad = {data = data, done = done} end) }

dofile("scripts/ADS_Utils.lua")
dofile("scripts/items/ADS_Canisters.lua")
dofile("scripts/items/ADS_GreaseBox.lua")
local canisters = ADS_Canisters
local player = {
    farmId = 1,
    rootNode = 1,
    hands = { spec_hands = {} },
    targeter = { getClosestTargetedNodeFromType = function() return targeted and targeted.rootNode end },
    getIsHoldingHandTool = function(self) return self.tool ~= nil end,
    getCanPickupHandTool = function(self) return self.canPickUp ~= false end,
    setCurrentHandTool = function(self, tool) self.tool = tool end
}
g_localPlayer = player

local function item(grams, fillType)
    return {
        grams = grams, fillType = fillType, rootNode = 2, components = {}, isAddedToPhysics = true,
        customEnvironment = "ADS", configFileName = "/mod/objects/greaseCartridge/greaseCartridge.xml",
        getFillUnitFillLevel = function(self) return self.grams end,
        getFillUnitFillType = function(self) return self.fillType end,
        getOwnerFarmId = function() return 1 end,
        addFillUnitFillLevel = function(self, _, index, amount, kind)
            assert(index == 1 and kind == self.fillType)
            local previous = self.grams
            self.grams = math.max(previous + amount, 0)
            return self.grams - previous
        end,
        removeFromPhysics = function(self) self.isAddedToPhysics = false end,
        setVisibility = function(self, visible) self.visible = visible end,
        register = function(self) assert(self.isVehicleSaved); self.registered = true end,
        delete = function(self) self.isDeleted = true end
    }
end

local function box(grams, fillType)
    local result = item(grams, fillType)
    result.configFileName = "/mod/objects/greaseCartridge/greaseCartridgeBox5.xml"
    result["spec_ADS.adsGreaseBox"] = { gramsPerCartridge = 400, slotCount = 5 }
    targeted = result
    return result
end

local function finishVehicle(fillType)
    assert(vehicleLoad.data.Filename == "/mod/objects/greaseCartridge/greaseCartridge.xml")
    assert(vehicleLoad.data.Configurations.fillUnit == fillType and vehicleLoad.data.OwnerFarmId == 1)
    assert(vehicleLoad.data.IsSaved == false and vehicleLoad.data.IsRegistered == false)
    local cartridge = item(400, fillType)
    vehicleLoad.done({cartridge}, VehicleLoadingState.OK)
    assert(not cartridge.registered and not cartridge.isAddedToPhysics and not cartridge.visible)
    assert(toolLoad.data.Filename == canisters.CARTRIDGE_HAND_FILENAME)
    return cartridge
end

local function finishTool()
    local handTool = {
        [canisters.HAND_TOOL_SPEC_NAME] = {},
        setCanisterVehicle = function(self, cartridge) self.cartridge = cartridge end,
        setHolder = function(self, holder) self.holder = holder end,
        register = function(self)
            assert(self.cartridge.registered)
            self.registered = true
        end,
        raiseActive = function() end,
        delete = function(self) self.isDeleted = true end
    }
    toolLoad.done(handTool, HandToolLoadingState.OK)
    return handTool
end

local source = box(2000, 3)
assert(not canisters.isGrippable(source), "the box itself is still a world object")
assert(canisters.getTargetCanister(player) == source)
assert(canisters.getTakeInHandText(source) == "Take: ads_grease_cartridge_name")
player.hands.spec_hands.heldItemNode = 8
assert(canisters.getTargetCanister(player) == nil and not canisters.gripServer(player, source))
player.hands.spec_hands.heldItemNode = nil
player.tool = {}
assert(not canisters.gripServer(player, source), "a held tool blocks extraction")
player.tool = nil
access = false
assert(canisters.getTargetCanister(player) == nil and not canisters.gripServer(player, source))
access = true
player.rootNode = 20
assert(not canisters.gripServer(player, source), "out of reach")
player.rootNode = 1

canisters.requestGrip(player, source)
assert(vehicleLoad ~= nil and source.grams == 2000)
assert(not canisters.gripServer(player, source), "another request cannot take a pending cartridge")
local cartridge = finishVehicle(3)
assert(source.grams == 2000 and not canisters.canTakeIntoHands(player))
local held = finishTool()
assert(source.grams == 1600 and held.cartridge == cartridge and cartridge.grams == 400)
assert(player.tool == held and held.registered and parked == cartridge)
canisters.clearStoredServer(cartridge)
player.tool = nil

source = box(75, 1)
assert(canisters.gripServer(player, source))
vehicleLoad.done({}, VehicleLoadingState.ERROR)
assert(warning == "ads_part_unavailable")
assert(source.grams == 75 and canisters.gripServer(player, source), "a failed vehicle load can be retried")
cartridge = finishVehicle(1)
toolLoad.done(nil, HandToolLoadingState.ERROR)
assert(cartridge.isDeleted and source.grams == 75, "a failed proxy load leaves the box intact")
assert(canisters.gripServer(player, source))
cartridge = finishVehicle(1)
player.hands.spec_hands.heldItemNode = 8
held = finishTool()
assert(held.isDeleted and cartridge.isDeleted and source.grams == 75 and not source.isDeleted)
player.hands.spec_hands.heldItemNode = nil

assert(canisters.gripServer(player, source))
cartridge = finishVehicle(1)
held = finishTool()
assert(cartridge.grams == 75 and held.cartridge == cartridge and source.isDeleted)
assert(canisters.getTargetCanister(player) == nil)

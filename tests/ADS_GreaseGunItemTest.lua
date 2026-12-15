-- Physical grease gun (objects/greaseGun/greaseGunItem.xml): ADS_Canisters
-- recognises it as a grippable tool item with its own hand proxy and grip
-- texts, and the shared proxy specialization leaves the primary action,
-- hint line and sounds to adsHandTools.
-- Retired inventory guns load for compatibility, then are deleted on the
-- server without touching the physical item or other tools.
-- Run from the mod root: texlua tests/ADS_GreaseGunItemTest.lua

g_currentModName = "ADS"; g_currentModDirectory = "/mod/"
local sent = {}
g_i18n = { getText = function(_, k) return k end }
g_server = {}
g_currentMission = { accessHandler = nil }
dofile("scripts/ADS_Config.lua")
ADS_CanisterEvent = { sendFeedback = function(c, f) sent[#sent + 1] = f end, broadcastParkState = function() end }
dofile("scripts/items/ADS_Canisters.lua")
local M = ADS_Canisters

local function newItem(path, env)
  return { customEnvironment = env or "ADS", configFileName = "/mod/" .. path, rootNode = 1 }
end

-- classification
local gun = newItem("objects/greaseGun/greaseGunItem.xml")
assert(M.isToolItem(gun) and M.isGrippable(gun), "grease gun is a grippable tool item")
assert(M.isToolItem(newItem("OBJECTS/GreaseGun/GreaseGunItem.xml")), "path match ignores case")
assert(not M.isToolItem(newItem("objects/greaseGun/greaseGunItem.xml", "OtherMod")), "only this mod's item")
assert(not M.isToolItem(newItem("objects/greaseGun/greaseGun.xml")), "the legacy hand tool is not an item")
assert(M.getHandToolFilenameFor(gun) == "/mod/objects/greaseGun/greaseGunHand.xml", "tool proxy filename")
assert(M.getTakeInHandText(gun) == "ads_part_take_in_hand", "neutral grip text")

-- A single grease cartridge goes into a firm grip with its own carry proxy; boxes of cartridges do not.
local cartridge = newItem("objects/greaseCartridge/greaseCartridge.xml")
assert(M.isGreaseCartridgeItem(cartridge) and M.isGrippable(cartridge), "a single cartridge is grippable")
assert(M.getHandToolFilenameFor(cartridge) == "/mod/objects/greaseCartridge/greaseCartridgeHand.xml",
  "cartridge carry proxy filename")
assert(not M.isGreaseCartridgeItem(newItem("objects/greaseCartridge/greaseCartridgeBox.xml")),
  "a box of cartridges is not a single cartridge")
assert(not M.isGreaseCartridgeItem(newItem("objects/greaseCartridge/greaseCartridge.xml", "OtherMod")),
  "only this mod's cartridge")

-- a refused grip speaks about a tool (validateGrip fails: gun is parked)
M.applyParkLocal = function() end
local player = { isDeleted = false }
local connection = {}
M.isParked = function(v) return v == gun end
assert(M.gripServer(player, gun, connection) == false)
assert(sent[#sent] == M.FEEDBACK.TOOL_UNAVAILABLE, "tool refusal code")
assert(M.getFeedbackText(M.FEEDBACK.TOOL_UNAVAILABLE) == "ads_tool_unavailable")
assert(M.getFeedbackText(M.FEEDBACK.TOOL_HANDS_FULL) == "ads_tool_hands_full")
assert(M.FEEDBACK.TOOL_HANDS_FULL < M.FEEDBACK.INSTALL_BLOCK_BASE, "tool codes stay below the block reasons")

-- A held tool proxy carries no part and cannot acquire an install point.
ADS_ConsumablePack = {
  isPack = function() return false end,
  getPartState = function() error("must not be asked for a tool proxy") end
}
local proxy = { [M.HAND_TOOL_SPEC_NAME] = { canPour = false, isToolProxy = true, vehicle = gun },
  getCarryingPlayer = function() return player end }
assert(M.findInstallTarget(proxy) == nil and not M.isPartHandTool(proxy), "tool proxy has no part")

-- proxy specialization: tool detection by specialization name
ADS_Audio = { loadToolSamples = function() error("tool proxy samples belong to adsHandTools") end }
I3DUtil = {}
dofile("scripts/items/ADS_CanisterHandTool.lua")
local H = adsCanisterHandTool
local registered = {}
g_inputBinding = { setActionEventTextPriority = function() end, setActionEventText = function() end,
  setActionEventActive = function() end }
InputAction = { ACTIVATE_HANDTOOL = "PRIMARY", ACTIVATE_HANDTOOL_SECONDARY = "SECONDARY", ADS_ITEM_DESTROY = "DESTROY" }
GS_PRIO_VERY_HIGH, GS_PRIO_LOW = 1, 2
local tool = { isClient = true, specializationNames = { "ADS.adsCanisterHandTool", "ADS.adsHandTools" },
  getNextDirtyFlag = function() return 1 end,
  getIsActiveForInput = function() return true end,
  addActionEvent = function(_, action) registered[#registered + 1] = action; return true, #registered end }
H.onLoad(tool)
local spec = tool["spec_ADS.adsCanisterHandTool"]
assert(spec.isToolProxy and not spec.canPour, "grease gun proxy is a tool proxy")
H.onRegisterActionEvents(tool)
assert(#registered == 2 and registered[1] == "SECONDARY" and registered[2] == "DESTROY",
  "tool proxy registers put down and destroy only")

-- Each hand proxy takes its own item's shop material without changing other guns.
I3DUtil.indexToObject = function(_, id, mappings) return mappings[id] end
setMaterialSlotName = function(node, index, name) node.slot, node.slotIndex = name, index end
ClassIds = { SHAPE = 1 }
getHasClassId = function(_, id) return id == ClassIds.SHAPE end
getNumOfChildren = function() return 0 end
StoreManager = { loadCategoryFromXML = function() end }
StoreItemUtil, EconomyManager = { getCosts = function() end }, { getBuyPrice = function() end }
ShopConfigScreen = { onClickOk = function() end, onYesNoBuy = function() end }
BuyVehicleData = { isValid = function() return true end }
Utils = { overwrittenFunction = function(base, callback)
  return function(object, ...) return callback(object, base, ...) end
end, prependedFunction = function(base, callback)
  return function(...) callback(...); return base(...) end
end, appendedFunction = function(base, callback)
  return function(...) base(...); return callback(...) end
end }
local nativeMaterialCalls = 0
VehicleConfigurationDataMaterial = { onLoadFinished = function(vehicle, config)
  nativeMaterialCalls = nativeMaterialCalls + 1
  if M.isToolItem(vehicle) and config.configName == "baseColor" then
    local body = vehicle.i3dMappings.body
    if body ~= nil then
      assert(body.slot == "adsGreaseGun_mat" and body.slotIndex == 0,
        "gun slot is prepared before native texture application")
    else
      local testerBody = vehicle.i3dMappings.testerBody
      assert(testerBody.slot == "adsBatteryTesterTrim" and testerBody.slotIndex == 1,
        "tester shop paint targets only the trim")
    end
  end
end }
local nativeColorItemCalls = 0
VehicleConfigurationItemColor = { onPostLoad = function(configItem, vehicle)
  nativeColorItemCalls = nativeColorItemCalls + 1
  if M.isToolItem(vehicle) and configItem.configName == "baseColor" then
    local body = vehicle.i3dMappings.body
    if body ~= nil then
      assert(body.slot == "adsGreaseGun_mat" and body.slotIndex == 0,
        "gun slot is prepared before VehicleConfigurationItemColor.onPostLoad")
    else
      local testerBody = vehicle.i3dMappings.testerBody
      assert(testerBody.slot == "adsBatteryTesterTrim" and testerBody.slotIndex == 1,
        "tester slot is prepared before VehicleConfigurationItemColor.onPostLoad")
    end
  end
end }
M.installShopHooks()
local shopGun = newItem("objects/greaseGun/greaseGunItem.xml")
shopGun.components = {}
shopGun.i3dMappings = { body = {} }
VehicleConfigurationItemColor.onPostLoad({ configName = "baseColor", configKey = "" }, shopGun)
VehicleConfigurationDataMaterial.onLoadFinished(shopGun, { configName = "baseColor" }, 2)
local foreignGun = newItem("objects/greaseGun/greaseGunItem.xml", "OtherMod")
foreignGun.components = {}
foreignGun.i3dMappings = { body = {} }
VehicleConfigurationItemColor.onPostLoad({ configName = "baseColor", configKey = "" }, foreignGun)
VehicleConfigurationDataMaterial.onLoadFinished(foreignGun, { configName = "baseColor" }, 3)
assert(foreignGun.i3dMappings.body.slot == nil and nativeMaterialCalls == 2 and nativeColorItemCalls == 2,
  "foreign items keep their slots and both native color loaders still run")
getMaterial = function(node, index) assert(index == 0); return node.material end
setMaterial = function(node, material, index) assert(index == 0); node.material = material end
getHasShaderParameter = function(node, name, index) return name == "colorScale" and index == 0 and node.color ~= nil end
getShaderParameter = function(node, _, index) assert(index == 0); return unpack(node.color) end
setShaderParameter = function(node, _, r, g, b, a, shared, index)
  assert(not shared and index == 0)
  node.color = { r, g, b, a }
end
tool.components = {}
tool.i3dMappings = { body = { material = "yellow", color = { 0.847, 0.342, 0.005, 1 } } }
local redGun = { components = {}, i3dMappings = { body = { material = "red", color = { 0.448, 0.007, 0.005, 1 } } } }
local blueGun = { components = {}, i3dMappings = { body = { material = "blue", color = { 0.007, 0.055, 0.342, 1 } } } }
H.setCanisterVehicle(tool, redGun)
assert(tool.i3dMappings.body.material == "red" and tool.i3dMappings.body.color[1] == 0.448,
  "held gun follows the purchased red body and colorScale")
local blueTool = { isClient = true, components = {}, i3dMappings = { body = { material = "yellow" } },
  specializationNames = { "ADS.adsCanisterHandTool", "ADS.adsHandTools" },
  getNextDirtyFlag = function() return 1 end, getCarryingPlayer = function() return nil end }
H.onLoad(blueTool)
H.setCanisterVehicle(blueTool, blueGun)
assert(blueTool.i3dMappings.body.material == "blue" and tool.i3dMappings.body.material == "red",
  "separate gun colors do not overwrite each other's materials")
assert(redGun.i3dMappings.body.material == "red" and blueGun.i3dMappings.body.material == "blue",
  "copying to the hand leaves physical item materials unchanged")

-- A joining client may receive the proxy before its physical item is available.
blueTool["spec_ADS.adsCanisterHandTool"].vehicle = nil
blueTool["spec_ADS.adsCanisterHandTool"].pendingVehicleId = 42
blueTool.i3dMappings.body.material = "yellow"
NetworkUtil = { getObject = function(id) assert(id == 42); return blueGun end }
M.applyParkLocal = function() end
H.onUpdate(blueTool, 16)
assert(blueTool.i3dMappings.body.material == "blue", "color follows the late-resolved vehicle on clients")

local tester = newItem("objects/batteryTester/batteryTesterItem.xml")
tester.components = {}
tester.i3dMappings = {testerBody = {[0] = "rubber", [1] = "trim", [2] = "housing", color = {0.17, 0.06, 0.06, 1}}}
VehicleConfigurationDataMaterial.onLoadFinished(tester, {configName = "baseColor"})
getMaterial = function(node, index) return node[index] end
setMaterial = function(node, material, index) node[index] = material end
getHasShaderParameter = function(_, name, index) return name == "colorScale" and index == 1 end
getShaderParameter = function(node, _, index) assert(index == 1); return unpack(node.color) end
setShaderParameter = function(node, _, r, g, b, a, shared, index)
  assert(not shared and index == 1)
  node.color = {r, g, b, a}
end
local testerHand = {
  isClient = true, components = {}, configFileName = "/mod/objects/batteryTester/batteryTesterHand.xml",
  i3dMappings = {testerBody = {[0] = "rubber", [1] = "trim", [2] = "housing"}},
  getNextDirtyFlag = function() return 1 end
}
H.onLoad(testerHand)
H.setCanisterVehicle(testerHand, tester)
local heldTester = testerHand.i3dMappings.testerBody
assert(heldTester.color[1] == 0.17 and heldTester[0] == "rubber" and heldTester[2] == "housing",
  "the held tester uses its trim color and keeps the rest of the body intact")

-- Retirement uses the real deferred deletion queue, outside load/inventory loops.
local updateables = {}
g_currentMission.addUpdateable = function(_, runner) updateables[#updateables + 1] = runner end
ADS_Audio.loadToolSamples = function() return {} end
dofile("scripts/items/ADS_HandTools.lua")
local T = adsHandTools
local deleted = {}
local function loadHandTool(filename, isServer, holder)
  local handTool = { configFileName = filename, isServer = isServer, isClient = not isServer,
    holder = holder, canBeSaved = true, getNextDirtyFlag = function() return 1 end,
    delete = function(self)
      deleted[#deleted + 1] = self
      self.holder = nil
      self.isDeleted = true
    end }
  T.onLoad(handTool)
  T.onPostLoad(handTool)
  return handTool
end
local oldCarried = loadHandTool("/mod/objects/greaseGun/greaseGun.xml", true, player)
local oldDropped = loadHandTool("\\MOD\\OBJECTS\\GREASEGUN\\GREASEGUN.XML", true)
local clientOld = loadHandTool("/mod/objects/greaseGun/greaseGun.xml", false, player)
local newProxy = loadHandTool("/mod/objects/greaseGun/greaseGunHand.xml", true, player)
local otherMod = loadHandTool("/otherMod/objects/greaseGun/greaseGun.xml", true)
local otherTool = loadHandTool("/mod/objects/unrelated/unrelated.xml", true)
assert(#deleted == 0 and #updateables == 1, "retirement is deferred and shares one queue")
assert(not oldCarried.canBeSaved and not oldDropped.canBeSaved, "retired guns cannot be saved again")
assert(T.getGunGrease(oldCarried) == 0, "retired tool has no unlimited grease before deletion")
assert(T.getGunGrease(newProxy) == 0, "a missing physical item cannot supply grease")
updateables[1]:update(16)
assert(#deleted == 2 and oldCarried.isDeleted and oldDropped.isDeleted,
  "both inventory and dropped legacy guns are removed")
assert(not clientOld.isDeleted, "clients leave deletion to the server")
assert(not newProxy.isDeleted and not otherMod.isDeleted and not otherTool.isDeleted,
  "physical proxy and unrelated tools survive retirement")
updateables[1]:update(16)
assert(#deleted == 2, "retirement does not repeat")

-- The surviving physical gun still supplies its actual fill level and grease type.
ADS_Consumables = { getGreaseTierByFillType = function(index) return index == 9 and "PREMIUM" or nil end }
local physicalGun = { getFillUnitFillLevel = function() return 320 end,
  getFillUnitCapacity = function() return 400 end, getFillUnitFillType = function() return 9 end }
newProxy.getCanisterVehicle = function() return physicalGun end
local grams, capacity, tier, fillType, limited = T.getGunGrease(newProxy)
assert(grams == 320 and capacity == 400 and tier == "PREMIUM" and fillType == 9 and limited,
  "physical grease gun retains its cartridge contents")
physicalGun.isDeleted = true
assert(T.getGunGrease(newProxy) == 0, "a deleted physical gun cannot become an unlimited gun")

print("ADS_GreaseGunItemTest: PASS")

-- Grease by vehicle side: legacy sector rules and target resolution, grease
-- amounts and qualities (ADS_Consumables), and the server flow of the held
-- gun (adsHandTools: strokes from the gun's grease into one named lubrication
-- point, refusals, reloading from a cartridge, streaming).
-- Run from the mod root: texlua tests/ADS_GreaseSidesTest.lua

g_currentModName = "ADS"; g_currentModDirectory = "/"
g_i18n = { getText = function(_, k) return k end }
math.atan2 = math.atan2 or function(y, x) return math.atan(y, x) end
math.clamp = math.clamp or function(v, a, b) return math.max(a, math.min(b, v)) end
ADS_Config = { HAND_TOOLS = { GREASE_SECTOR_HALF_ANGLE = 45, GREASE_SECTOR_SERVER_TOLERANCE = 20,
  GREASE_STROKE_GRAMS = 8, GREASE_MAX_VEHICLE_DISTANCE = 6, GREASE_CARTRIDGE_REACH = 2.5 },
  CONSUMABLES = { GREASE_POINT_GRAMS = { chassisLubrication = 40, hitchLubrication = 30, loaderLubrication = 50,
    workUnitLubrication = 60 }, GREASE_REFERENCE_MASS_TONS = 8, GREASE_SIZE_FACTOR_MIN = 0.6,
    GREASE_SIZE_FACTOR_MAX = 2.0, GREASE_HARVEST_WORK_UNIT_MULTIPLIER = 3 },
  TUTORIAL = { MESSAGES = {} } }
local FILL_TYPE_NAMES = { [101] = "ADS_GREASE_LIZARD", [102] = "ADS_GREASE_ORIGINAL", [103] = "ADS_GREASE_PREMIUM" }
g_fillTypeManager = { getFillTypeNameByIndex = function(_, i) return FILL_TYPE_NAMES[i] end }
ToolType = { UNDEFINED = 0 }
AdvancedDamageSystem = { getVehicleCapability = function(v, name)
  local caps = v.spec_AdvancedDamageSystem.adsVehicleCapabilities
  return caps ~= nil and caps[name] end }
-- Vehicle space = world space shifted by the root position (no rotation).
worldToLocal = function(node, x, y, z) return x - node.x, y, z - node.z end
dofile("scripts/core/ADS_Consumables.lua")
local C = ADS_Consumables
local S = C.LUBRICATION_SIDES
local dirty = 0
C.raiseDirty = function() dirty = dirty + 1 end

local function near(a, b) return math.abs(a - b) < 1e-6 end

-- sectors: +-45 degrees around the length axis
assert(C.classifyLubricationSide(0, 1) == S.FRONT)
assert(C.classifyLubricationSide(1, 1) == S.FRONT, "the 45 degree edge is still front")
assert(C.classifyLubricationSide(1, 0.9) == S.SIDE)
assert(C.classifyLubricationSide(-1, 0) == S.SIDE, "left and right mirror")
assert(C.classifyLubricationSide(0.5, -1) == S.REAR)
assert(C.classifyLubricationSide(0, 0) == nil)

local function newVehicle(caps, levels, rootX, rootZ, size)
  local consumables = {}
  for key, level in pairs(levels) do consumables[key] = { level = level } end
  caps.requiresLubrication = caps.workUnitLubricationEnabled or caps.frontAxleSteeringLubricationEnabled
    or caps.loaderEquipmentLubricationEnabled or caps.hitchLubricationEnabled or false
  return { isServer = true, rootNode = { x = rootX or 0, z = rootZ or 0 }, size = size or {},
    spec_AdvancedDamageSystem = { adsVehicleCapabilities = caps, consumables = consumables },
    getDistanceToNode = function() return 2 end }
end

-- the body centre, not the root node, is the reference (size offsets)
local offset = newVehicle({}, {}, 0, 0, { lengthOffset = 2 })
assert(C.getLubricationSideAt(offset, 0, 0, 1.5) == S.REAR, "behind the body centre")

-- tractor: front axle at the front, hitch at the rear, nothing on the sides
local tractor = newVehicle({ frontAxleSteeringLubricationEnabled = true, hitchLubricationEnabled = true },
  { chassisLubrication = 0.3, hitchLubrication = 0.5 })
local target, side, keys, reason = C.findLubricationTarget(tractor, 0, 0, 3)
assert(target == tractor and side == S.FRONT and keys[1] == "chassisLubrication" and reason == nil)
assert(C.getLubricationPointsName(keys) == "front_axle")
_, side, keys, reason = C.findLubricationTarget(tractor, 0, 0, -3)
assert(side == S.REAR and keys[1] == "hitchLubrication" and reason == nil)
_, _, _, reason = C.findLubricationTarget(tractor, 2, 0, 0)
assert(reason == C.GREASE_BLOCK_REASONS.NO_POINT, "no point on the side of a tractor")

-- an attached plough without grease points falls back to the tractor hitch
local plough = newVehicle({}, {}, 0, -4)
plough.getRootVehicle = function() return tractor end
target, side, keys, reason = C.findLubricationTarget(plough, 0, 0, -3.5)
assert(target == tractor and side == S.REAR and keys[1] == "hitchLubrication" and reason == nil)

-- a vehicle without grease points at all
_, _, _, reason = C.findLubricationTarget(newVehicle({}, {}), 0, 0, 3)
assert(reason == C.GREASE_BLOCK_REASONS.NOT_REQUIRED)
assert(select(4, C.findLubricationTarget(nil, 0, 0, 0)) == C.GREASE_BLOCK_REASONS.NO_VEHICLE)

-- single point vehicles still need the right side (combine: work unit)
local combine = newVehicle({ workUnitLubricationEnabled = true }, { workUnitLubrication = 0.2 })
assert(select(4, C.findLubricationTarget(combine, 0, 0, 3)) == C.GREASE_BLOCK_REASONS.NO_POINT)
assert(select(4, C.findLubricationTarget(combine, 3, 0, 0)) == nil)

-- forestry: one side greases the boom and the work unit together
local harvester = newVehicle({ workUnitLubricationEnabled = true, loaderEquipmentLubricationEnabled = true,
  frontAxleSteeringLubricationEnabled = true }, { workUnitLubrication = 0.9, loaderLubrication = 0.4, chassisLubrication = 1 })
_, side, keys = C.findLubricationTarget(harvester, -3, 0, 0.5)
assert(side == S.SIDE and #keys == 2 and C.getLubricationPointsName(keys) == "loader_work_unit")
assert(near(C.getLubricationLevel(harvester, keys), 0.4), "the lowest point sets the bar")
assert(select(4, C.findLubricationTarget(harvester, 0, 0, 3)) == C.GREASE_BLOCK_REASONS.ALREADY_FULL)
-- a stroke is shared by the points in proportion to their size and never overfills
local used, level = C.addGrease(harvester, keys, 200, "ORIGINAL")
local consumables = harvester.spec_AdvancedDamageSystem.consumables
assert(near(consumables.workUnitLubrication.level, 1) and near(consumables.loaderLubrication.level, 1) and near(level, 1))
assert(near(used, 0.1 * 60 + 0.6 * 50), "only the grams that fit are used")

-- point size: machine mass and the harvest work unit
ADS_VehicleProfile = { getGreaseMassTons = function(v) return v.massTons end }
local bigCombine = newVehicle({ workUnitLubricationEnabled = true, hasHarvestProcessingSystem = true },
  { workUnitLubrication = 0 })
bigCombine.massTons = 18
assert(near(C.getLubricationPointGrams(bigCombine, "workUnitLubrication"), 60 * 3 * math.sqrt(18 / 8)))
local compact = newVehicle({ frontAxleSteeringLubricationEnabled = true }, { chassisLubrication = 0 })
compact.massTons = 1.5
assert(near(C.getLubricationPointGrams(compact, "chassisLubrication"), 40 * 0.6), "small machines stop at the minimum factor")
local strokes = 0
while C.getLubricationLevel(bigCombine, { "workUnitLubrication" }) < C.LUBRICATION_LEVEL_FULL and strokes < 100 do
  C.addGrease(bigCombine, { "workUnitLubrication" }, 8, "ORIGINAL"); strokes = strokes + 1
end
assert(strokes >= 30, "a big combine takes many more clicks than a tractor")
ADS_VehicleProfile = nil

-- grease types mix by volume; the badge shows the type with the largest share
local mixed = newVehicle({ frontAxleSteeringLubricationEnabled = true }, { chassisLubrication = 0.5 })
local point = mixed.spec_AdvancedDamageSystem.consumables.chassisLubrication
point.greaseShares = { LIZARD = 1 }
C.addGrease(mixed, { "chassisLubrication" }, 20, "PREMIUM")
assert(near(point.greaseShares.LIZARD, 0.5) and near(point.greaseShares.PREMIUM, 0.5), "half Lizard, half Premium")
C.addGrease(mixed, { "chassisLubrication" }, 8, "PREMIUM")
assert(near(point.level, 1) and point.tier == "PREMIUM", "fresh grease pushes the old out of a full point")
C.addGrease(newVehicle({}, {}), {}, 8, "PREMIUM")

-- server side check from the player's position with 20 degrees of slack
assert(C.isPositionNearLubricationSide(tractor, S.FRONT, 1.5, 0, 1.2), "~51 degrees still passes as front")
assert(not C.isPositionNearLubricationSide(tractor, S.FRONT, 2, 0, 0.5), "~76 degrees is a side")
assert(C.isPositionNearLubricationSide(tractor, S.SIDE, 2, 0, 0))
assert(not C.isPositionNearLubricationSide(tractor, S.REAR, 0, 0, 3))

-- server flow of the grease gun: one click, one stroke of +20 %
local manualGrease = {}
ADS_Maintenance = {
  PROCEDURE_TYPES = { LUBRICATE = "lubricate" },
  recordManualService = function(vehicle, procedure, key, tier, price)
    manualGrease[#manualGrease + 1] = {vehicle = vehicle, procedure = procedure, key = key, tier = tier, price = price}
  end
}
dofile("scripts/items/ADS_HandTools.lua")
local H = adsHandTools
local SPEC = "spec_ADS.adsHandTools"
local player = { rootNode = 1, getPosition = function() return 0, 0, 2.5 end }
g_currentMission = { accessHandler = { canPlayerAccess = function() return true end }, connectionsToPlayer = {} }
local raised = 0
-- The gun greases a named point; only the front axle point is within the player's reach.
ADS_ServicePoints = { isLubricationPointWithinReach = function(vehicle, key)
  return key == "chassisLubrication" and C.isConsumableApplicable ~= nil
    and vehicle.spec_AdvancedDamageSystem.adsVehicleCapabilities.frontAxleSteeringLubricationEnabled == true
end }
local FRONT = "chassisLubrication"
-- A fill unit in grams, like the gun and the cartridges.
local function newFillItem(grams, fillType, extra)
  local item = extra or {}
  item.fill = { level = grams, fillType = fillType }
  item.getFillUnitFillLevel = function(self) return self.fill.level end
  item.getFillUnitCapacity = function() return 400 end
  item.getFillUnitFillType = function(self) return self.fill.level > 0 and self.fill.fillType or 0 end
  item.getOwnerFarmId = function() return 1 end
  item.addFillUnitFillLevel = function(self, farmId, unit, delta, fillType)
    if self.fill.level <= 0 then self.fill.fillType = fillType end
    self.fill.level = math.max(0, math.min(400, self.fill.level + delta))
  end
  item.delete = function(self) self.isDeleted = true end
  return item
end
local gunItem = newFillItem(400, 102)
local gun = { isServer = true, isClient = false, configFileName = "objects/greaseGun/greaseGunHand.xml",
  getNextDirtyFlag = function() return 4 end, raiseDirtyFlags = function() raised = raised + 1 end,
  raiseActive = function() end, getCarryingPlayer = function() return player end,
  getCanisterVehicle = function() return gunItem end,
  applyGreaseServer = H.applyGreaseServer, reloadGreaseServer = H.reloadGreaseServer }
H.onLoad(gun)
H.onPostLoad(gun)
local spec = gun[SPEC]
assert(spec.toolKind == "greaseGun")
local tractorConsumables = tractor.spec_AdvancedDamageSystem.consumables
tractorConsumables.chassisLubrication.level = 0.3

-- refused: the hitch point is out of reach; the tractor has no loader point
assert(not gun:applyGreaseServer(tractor, "hitchLubrication", nil))
assert(not gun:applyGreaseServer(tractor, "loaderLubrication", nil))
-- another player's connection cannot grease
local connection = {}
g_currentMission.connectionsToPlayer[connection] = { rootNode = 2 }
assert(not gun:applyGreaseServer(tractor, FRONT, connection))
assert(near(tractorConsumables.chassisLubrication.level, 0.3), "refusals change nothing")
assert(#manualGrease == 0, "refusals never confirm lubrication")

-- each 8 g stroke adds 20 % to the 40 g front axle only, takes the grams
-- from the gun and syncs at once
local syncsBefore = dirty
assert(gun:applyGreaseServer(tractor, FRONT, nil))
assert(near(tractorConsumables.chassisLubrication.level, 0.5) and near(spec.greaseLevel, 0.5) and spec.greaseStrokeCount == 1)
assert(near(tractorConsumables.hitchLubrication.level, 0.5), "the hitch is not touched")
assert(near(gunItem.fill.level, 392) and near(spec.gunGrams, 392) and spec.gunTierIndex == 2, "grams leave the gun")
assert(dirty == syncsBefore + 1 and raised >= 1)
assert(#manualGrease == 1 and manualGrease[1].vehicle == tractor
  and manualGrease[1].procedure == "lubricate" and manualGrease[1].key == "chassisLubrication"
  and manualGrease[1].tier == "ORIGINAL" and manualGrease[1].price == 0,
  "a real gun stroke confirms only its serviced point without another charge")
for _ = 1, 3 do assert(gun:applyGreaseServer(tractor, FRONT, nil)) end
assert(near(tractorConsumables.chassisLubrication.level, 1) and spec.greaseStrokeCount == 4, "capped at full")
assert(not gun:applyGreaseServer(tractor, FRONT, nil), "a full point takes no more")

-- an empty gun greases nothing
tractorConsumables.chassisLubrication.level = 0.2
gunItem.fill.level = 0
assert(not gun:applyGreaseServer(tractor, FRONT, nil) and near(tractorConsumables.chassisLubrication.level, 0.2))

-- the last grams are a short stroke
gunItem.fill.level = 3; gunItem.fill.fillType = 101
assert(gun:applyGreaseServer(tractor, FRONT, nil))
assert(near(tractorConsumables.chassisLubrication.level, 0.2 + 3 / 40) and near(gunItem.fill.level, 0))
assert(tractorConsumables.chassisLubrication.tier == "ORIGINAL", "a little Lizard barely changes the mix")

-- reloading from a cartridge: the rest in the gun is lost, the cartridge is used up
getWorldTranslation = function(node) return node.x or 0, 0, node.z or 0 end
MathUtil = { vector3Length = function(x, y, z) return math.sqrt(x * x + y * y + z * z) end }
gunItem.fill.level = 100; gunItem.fill.fillType = 101
local cartridge = newFillItem(400, 103, { customEnvironment = "ADS", rootNode = { x = 0, z = 3.5 },
  configFileName = "C:/mods/ADS/objects/greaseCartridge/greaseCartridge.xml" })
assert(H.isGreaseCartridge(cartridge))
-- at runtime g_currentModName is no longer this mod: the cartridge must still count
g_currentModName = "OtherMod"
assert(H.isGreaseCartridge(cartridge), "cartridge check must not depend on runtime g_currentModName")
g_currentModName = "ADS"
local farCartridge = newFillItem(400, 103, { customEnvironment = "ADS", rootNode = { x = 0, z = 9 },
  configFileName = "C:/mods/ADS/objects/greaseCartridge/greaseCartridge.xml" })
assert(not gun:reloadGreaseServer(farCartridge, nil) and not farCartridge.isDeleted, "out of reach")
assert(not gun:reloadGreaseServer(tractor, nil), "only cartridges load the gun")
assert(gun:reloadGreaseServer(cartridge, nil))
assert(near(gunItem.fill.level, 400) and gunItem.fill.fillType == 103 and cartridge.isDeleted)
assert(spec.greaseReloadCount == 1 and near(spec.gunGrams, 400) and spec.gunTierIndex == 3)
assert(not gun:reloadGreaseServer(cartridge, nil), "a used cartridge is gone")

-- a box of 10 cartridges: one reload takes one cartridge, the box stays
VehiclePropertyState = { SHOP_CONFIG = 99 }
dofile("scripts/items/ADS_GreaseBox.lua")
local function newBox(grams, fillType)
  local box = newFillItem(grams, fillType, { customEnvironment = "ADS", rootNode = { x = 0, z = 3.0 },
    configFileName = "C:/mods/ADS/objects/greaseCartridge/greaseCartridgeBox.xml" })
  box.getFillUnitCapacity = function() return 4000 end
  box.addFillUnitFillLevel = function(self, farmId, unit, delta) self.fill.level = math.max(0, self.fill.level + delta) end
  box["spec_ADS.adsGreaseBox"] = { gramsPerCartridge = 400, slotCount = 10, groups = {}, caps = {} }
  return box
end
local box = newBox(4000, 103)
assert(H.isGreaseCartridge(box) and ADS_GreaseBox.getCartridgeCount(box) == 10)
assert(not gun:reloadGreaseServer(box, nil) and near(box.fill.level, 4000), "a full gun of the same grease is not reloaded")
gunItem.fill.level = 50
assert(gun:reloadGreaseServer(box, nil))
assert(near(gunItem.fill.level, 400) and gunItem.fill.fillType == 103, "one cartridge fills the gun")
assert(near(box.fill.level, 3600) and not box.isDeleted and ADS_GreaseBox.getCartridgeCount(box) == 9)
-- a full gun may switch to another grease; the last cartridge empties and removes the box
local lizardBox = newBox(400, 101)
assert(ADS_GreaseBox.getCartridgeCount(lizardBox) == 1)
assert(gun:reloadGreaseServer(lizardBox, nil))
assert(near(gunItem.fill.level, 400) and gunItem.fill.fillType == 101 and lizardBox.isDeleted)
-- the half box is recognised by its specialization, not by the file name
local halfBox = newBox(2000, 102)
halfBox.configFileName = "C:/mods/ADS/objects/greaseCartridge/greaseCartridgeBox5.xml"
halfBox["spec_ADS.adsGreaseBox"].slotCount = 5
assert(H.isGreaseCartridge(halfBox) and ADS_GreaseBox.getCartridgeCount(halfBox) == 5)
-- a single cartridge is no box
assert(ADS_GreaseBox.getGramsPerCartridge(cartridge) == nil)

-- the retired hand tool has no physical item and cannot grease anything
local legacy = { isServer = true, isClient = false, configFileName = "objects/greaseGun/greaseGun.xml",
  getNextDirtyFlag = function() return 4 end, raiseDirtyFlags = function() end, raiseActive = function() end,
  getCarryingPlayer = function() return player end, applyGreaseServer = H.applyGreaseServer }
H.onLoad(legacy); H.onPostLoad(legacy)
local levelBeforeLegacyStroke = tractorConsumables.chassisLubrication.level
assert(not legacy:applyGreaseServer(tractor, FRONT, nil))
assert(near(tractorConsumables.chassisLubrication.level, levelBeforeLegacyStroke),
  "retired tool cannot change lubrication before deletion")

-- out of reach: the point itself decides
tractorConsumables.chassisLubrication.level = 0.2
local pointReach = ADS_ServicePoints.isLubricationPointWithinReach
ADS_ServicePoints.isLubricationPointWithinReach = function() return false end
assert(not gun:applyGreaseServer(tractor, FRONT, nil))
ADS_ServicePoints.isLubricationPointWithinReach = pointReach

-- stream: counter and level are written and read symmetrically; a new count
-- is one stroke on the remote client
local buffer = {}
streamWriteBool = function(_, v) buffer[#buffer + 1] = v; return v end
streamWriteUIntN = function(_, v) buffer[#buffer + 1] = v end
streamWriteFloat32 = function(_, v) buffer[#buffer + 1] = v end
local readIndex = 0
local function nextValue() readIndex = readIndex + 1; return buffer[readIndex] end
streamReadBool, streamReadUIntN, streamReadFloat32 = nextValue, nextValue, nextValue
-- Dirty flags contain one bit; keep the stub compatible with Lua 5.1.
bit32 = bit32 or { btest = function(a, b) return a % (2 * b) >= b end }
spec.greaseStrokeCount = 7; spec.greaseLevel = 0.42; spec.greaseReloadCount = 3
H.onWriteUpdateStream(gun, 0, { getIsServer = function() return false end }, 4)
local played = 0
ADS_Audio = { play = function() played = played + 1 end }
local remote = { raiseActive = function() end, getCarryingPlayer = function() return nil end }
remote["spec_ADS.adsHandTools"] = { samples = { greaseGun = {} }, greaseStrokeCount = 6, greaseReloadCount = 3 }
H.onReadUpdateStream(remote, 0, 0, { getIsServer = function() return true end })
local remoteSpec = remote[SPEC]
assert(remoteSpec.greaseStrokeCount == 7 and near(remoteSpec.greaseLevel, 0.42) and readIndex == #buffer)
assert(remoteSpec.gunGreaseKnown and near(remoteSpec.gunGrams, 400) and remoteSpec.gunTierIndex == 1)
assert(played == 1, "a new stroke plays the pump sound")

-- workshop greasing fills the point with the ordered grease type (the
-- recommended one by default) and pushes all old grease out
tractorConsumables.chassisLubrication.level = 0.3
assert(C.lubricatePoint(tractor, "chassisLubrication", "premium"))
assert(tractorConsumables.chassisLubrication.level == 1 and tractorConsumables.chassisLubrication.greaseShares.PREMIUM == 1
  and tractorConsumables.chassisLubrication.tier == "PREMIUM")
assert(C.lubricatePoint(tractor, "chassisLubrication", nil))
assert(tractorConsumables.chassisLubrication.greaseShares.ORIGINAL == 1 and tractorConsumables.chassisLubrication.tier == "ORIGINAL")
assert(C.lubricatePoint(tractor, "chassisLubrication", "LIZARD") and tractorConsumables.chassisLubrication.tier == "LIZARD")

-- far from the cab door (Enterable returns math.huge outside interactionRadius,
-- e.g. a ROPA Tiger front axle): a point within reach still takes grease
tractorConsumables.chassisLubrication.level = 0.2
tractor.getDistanceToNode = function() return math.huge end
assert(gun:applyGreaseServer(tractor, FRONT, nil), "door distance must not block a reachable point")
assert(tractorConsumables.chassisLubrication.level > 0.2)

print("ADS_GreaseSidesTest: PASS")

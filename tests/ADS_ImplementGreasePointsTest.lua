-- Tillage grease geometry and a server-authorized service stroke at full level.
g_currentModDirectory, g_currentModName = "", "ADS_TEST"
math.clamp = function(value, low, high) return math.min(math.max(value, low), high) end
dofile("scripts/ADS_Config.lua")
dofile("scripts/core/ADS_VehicleCatalog.lua")
dofile("scripts/core/catalog/plows.lua")
dofile("scripts/core/catalog/tillage.lua")
dofile("scripts/core/ADS_VehicleProfile.lua")
dofile("scripts/core/ADS_ServicePoints.lua")
dofile("scripts/core/ADS_Consumables.lua")
dofile("scripts/core/ADS_ImplementState.lua")

local SP = ADS_ServicePoints
local JOINT, BEARING = "implementJointLubrication", "implementBearingLubrication"
local nodes = {
    [1] = {name = "frame", x = 0, y = 0, z = 0},
    [2] = {name = "leftWing", parent = 1, x = 1, y = 0.8, z = 0},
    [3] = {name = "rollerSupport", parent = 2, x = 1, y = -0.3, z = -2},
    [4] = {name = "roller01", parent = 3, x = 0, y = 0, z = 0},
    [5] = {name = "disc01", parent = 2, x = 1, y = -0.3, z = -1},
    [6] = {name = "wheel", parent = 1, x = 0, y = 0.5, z = -1},
    [7] = {name = "rollerHidden", parent = 3, x = 0, y = 0, z = -1, hidden = true},
    [8] = {name = "drawbar", parent = 1, x = 0, y = 0.5, z = 1},
    [9] = {name = "foliageBendingNodeBack", parent = 1, x = 4, y = 3, z = -5},
    [10] = {name = "animations", parent = 1, x = 0, y = 0, z = 0},
    [11] = {name = "foldingArmLeft", parent = 10, x = -2, y = 3, z = 3},
    [12] = {name = "aiMarkerBack", parent = 1, x = 4, y = 3, z = -6},
    [13] = {name = "leftOuterArmJoint", parent = 2, x = 3, y = 0.25, z = 0},
    [14] = {name = "upperHinge", parent = 1, x = 0.1, y = 2.8, z = 0},
    [15] = {name = "outboardHinge", parent = 1, x = 2.5, y = 0.8, z = 0},
    [16] = {name = "wingComponent", x = 1.5, y = 2.5, z = 0},
    [17] = {name = "wingPhysicsHinge", parent = 16, x = 0, y = 0, z = 0},
    [18] = {name = "loaderFrame", parent = 1, x = 0, y = 0.3, z = -0.5},
    [19] = {name = "boomPivot", parent = 18, x = 0, y = 1.6, z = -0.15}
}
getParent = function(node) return nodes[node].parent or 0 end
getName = function(node) return nodes[node].name end
getVisibility = function(node) return nodes[node].hidden ~= true end
local function origin(node)
    if node == 0 then return 0, 0, 0 end
    local x, y, z = origin(getParent(node))
    local value = nodes[node]
    return x + value.x, y + value.y, z + value.z
end
localToWorld = function(node, x, y, z)
    local ox, oy, oz = origin(node)
    return ox + x, oy + y, oz + z
end
localToLocal = function(node, target, x, y, z)
    local tx, ty, tz = origin(target)
    local wx, wy, wz = localToWorld(node, x, y, z)
    return wx - tx, wy - ty, wz - tz
end
getTranslation = function(node)
    local value = nodes[node]
    return value.x, value.y, value.z
end

local function implement(profile, foldable, configFile)
    return {
        rootNode = 1, isServer = true, configFileName = configFile,
        size = {width = 6, height = 2, length = 5},
        getOwnerFarmId = function() return 1 end,
        spec_AdvancedDamageSystemImplement = {
            implementCapabilities = {tillageProfile = profile, hasFoldable = foldable}
        }
    }
end

local rigid = implement("subsoiler", false)
rigid.spec_speedRotatingParts = {speedRotatingParts = {{repr = 6}}}
assert(SP.getLubricationPointOffset(rigid, JOINT) == nil)
assert(SP.getLubricationPointOffset(rigid, BEARING) == nil, "transport wheels are not working bearings")

local hinged = implement("plow", false)
hinged.spec_plow = {rotationPart = {turnAnimation = "rotatePlow"}}
assert(SP.getLubricationPointOffset(hinged, JOINT) ~= nil, "a reversible plow has a turnover pivot")
assert(SP.getLubricationPointOffset(hinged, BEARING) == nil)

local function rotationValue(node, angle)
    return {name = "rotation", node = node, startValue = {0, 0, 0}, endValue = {0, 0, angle}}
end
local profiles = {
    {"poettinger/servoT6000Plus/servoT6000Plus", "armRotateFrontPartJoint"},
    {"lemken/titan18/titan18", "mainArm"},
    {"kverneland/pw10012/pw10012", "componentJointArm"}
}
for _, profile in ipairs(profiles) do
    local plow = implement("plow", false, "data/vehicles/" .. profile[1] .. ".xml")
    plow.i3dMappings = {[profile[2]] = {nodeId = 8}}
    plow.spec_plow = hinged.spec_plow
    plow.spec_animatedVehicle = {animations = {rotatePlow = {parts = {{animationValues = {rotationValue(2, 1.6)}}}}}}
    local offset = SP.getLubricationPointOffset(plow, JOINT)
    assert(offset.node == 1 and offset[3] == nodes[8].z and math.abs(offset[1] - nodes[8].x) < 0.1,
        "catalog point has priority over the animated joint: " .. profile[1])
end

local combiplow = implement("subsoiler", false, "data/vehicles/agrisem/combiplow/combiplow.xml")
combiplow.i3dMappings = {attacherJointBackArmBottom = {nodeId = 8}}
local rearHitch = SP.getLubricationPointOffset(combiplow, JOINT)
assert(rearHitch ~= nil and rearHitch.node == 1 and rearHitch[3] == nodes[8].z,
    "the rigid Combiplow frame has an articulated rear hitch")
assert(SP.getLubricationPointOffset(combiplow, BEARING) == nil)

local eco = implement("cultivator", false, "data/vehicles/knoche/ecoCultivator300/ecoCultivator300.xml")
eco.spec_cultivator = {useDeepMode = true}
eco.i3dMappings = {backArm = {nodeId = 8}}
eco.spec_speedRotatingParts = {speedRotatingParts = {{repr = 4}}}
local ecoPivot = SP.getLubricationPointOffset(eco, JOINT)
assert(ecoPivot ~= nil and ecoPivot.node == 1 and ecoPivot[3] == nodes[8].z,
    "the rigid Knoche frame has a serviceable rear roller arm pivot")
assert(SP.getLubricationPointOffset(eco, BEARING) ~= nil, "the Knoche still has its working bearing point")
local ecoCaps = eco.spec_AdvancedDamageSystemImplement.implementCapabilities
ADS_ImplementState.detectCapabilities(eco)
assert(ecoCaps.hasRotatingSoilBearings, "the same rear roller enables the component on the Knoche")
nodes[3].hidden = true
assert(ADS_ImplementState.findBearingGreaseNode(eco, true) == nil, "the hidden roller is not a marker candidate")
ADS_ImplementState.detectCapabilities(eco)
assert(ecoCaps.hasRotatingSoilBearings, "pose visibility does not remove the component")
nodes[3].hidden = nil

local cultivator = implement("cultivator", true)
cultivator.spec_foldable = {foldingParts = {{animationName = "foldingOuter"}, {animationName = "foldingInner"}}}
cultivator.spec_animatedVehicle = {animations = {
    foldingOuter = {parts = {{animationValues = {
        rotationValue(9, 3.14),
        rotationValue(11, 3.14),
        rotationValue(12, 3.14),
        rotationValue(13, 3.05),
        rotationValue(14, 3.05),
        rotationValue(17, 3.05)
    }}}},
    foldingInner = {parts = {{animationValues = {
        {name = "rotation", node = 8, startValue = {0, 0, 0}, endValue = {0.25, 0, 0}},
        rotationValue(2, 1.6),
        rotationValue(15, 1.6)
    }}}}
}}
cultivator.spec_speedRotatingParts = {speedRotatingParts = {{repr = 5}, {repr = 4}, {repr = 7}}}
local joint = SP.getLubricationPointOffset(cultivator, JOINT)
local bearing = SP.getLubricationPointOffset(cultivator, BEARING)
assert(joint.node == 1 and joint[1] > 1 and joint[1] < 1.1 and joint[2] < 0.9,
    "marker uses the low central hinge ahead of high, outboard and wing-mounted pivots")
assert(bearing.node == 3 and bearing[2] > 0 and bearing[2] < 0.1 and bearing[3] > -0.1,
    "visible roller wins over disc and hidden roller, with small visual clearance")
local x, y, z = SP.getOffsetPosition(cultivator, bearing)
assert(SP.getInspectionPointOffset(cultivator, BEARING) == bearing, "inspection reuses the visible grease marker")
assert(SP.getVisualPointCondition(cultivator, BEARING) == "ads_inspection_status_lubricated")
assert(SP.getVisualPointCondition(rigid, BEARING) == nil, "rigid implement has no bearing reading")
local finding = assert(SP.getFindingOffset(cultivator, "cultivatorTines"), "supported implement has a finding marker")
local fx, fy, fz = SP.getOffsetPosition(cultivator, finding)
local separation = ADS_Config.SERVICE_POINTS.POINT_MIN_SEPARATION
assert((fx - x)^2 + (fy - y)^2 + (fz - z)^2 >= separation^2,
    "finding marker leaves room for the grease inspection point")
assert(SP.getFindingOffset(implement("none", false), "cultivatorTines") == nil,
    "unsupported implements do not acquire inspection findings")

local managed = implement("cultivator", true)
managed.spec_workArea = {workAreas = {{functionName = "processCultivatorArea", start = 5, width = 2}}}
managed.spec_connectionHoses = {hoseNodes = {{type = "electric", node = 4}, {type = "hydraulicIn", node = 8}}}
managed.spec_cylindered = {movingParts = {{node = 14, translatingParts = {{node = 15}}},
    {node = 3, translatingParts = {{node = 4}}}}}
assert(SP.getFindingOffset(managed, "cultivatorTines").node == 5, "tool finding prefers the wider end of the work area")
assert(SP.getFindingOffset(managed, "implementHydraulicHoses").node == 8, "hose finding uses the hydraulic source on the implement")
assert(SP.getFindingOffset(managed, "implementHydraulicCylinders").node == 3, "cylinder finding skips an out-of-reach cylinder")
local modTool = implement("cultivator", true)
modTool.spec_attachable = {inputAttacherJoints = {{node = 8}}}
modTool.spec_speedRotatingParts = cultivator.spec_speedRotatingParts
assert(SP.getFindingOffset(modTool, "implementHydraulicHoses").node == 8,
    "when the model has no exposed hose node the check falls back to the hitch, not the grease point")

nodes[2].x = nodes[2].x + 1
local movedX = SP.getOffsetPosition(cultivator, bearing)
assert(movedX == x + 1, "the point moves with its support")
nodes[2].x = nodes[2].x - 1
assert(not SP.isLubricationPointWithinReach(cultivator, BEARING, x, y, z - 10))
assert(SP.isLubricationPointWithinReach(cultivator, BEARING, x, y, z))
assert(SP.getLubricationPointOffset(cultivator, "workUnitLubrication") == nil)
cultivator.spec_AdvancedDamageSystemImplement.isExcludedByPlayer = true
assert(not ADS_Consumables.canAcceptGrease(cultivator, {BEARING}, "ORIGINAL"))
cultivator.spec_AdvancedDamageSystemImplement.isExcludedByPlayer = false

local disc = implement("discHarrow", false)
disc.spec_speedRotatingParts = {speedRotatingParts = {{repr = 5}}}
assert(SP.getLubricationPointOffset(disc, BEARING) ~= nil)
local catros = implement("discHarrow", false, "data/vehicles/amazone/catrosXL/catrosXL.xml")
catros.spec_speedRotatingParts = disc.spec_speedRotatingParts
assert(SP.getLubricationPointOffset(catros, BEARING) == nil, "sealed Catros disc hubs are skipped")
catros.spec_cultivator = {}
ADS_ImplementState.detectCapabilities(catros)
assert(catros.spec_AdvancedDamageSystemImplement.implementCapabilities.hasRotatingSoilBearings,
    "sealed Catros disc hubs still have a wear component")

local disabled = implement("cultivator", false)
disabled.i3dMappings = {adsGreaseToolBearings = {nodeId = 3}}
local resolvePresence = ADS_VehicleProfile.resolveComponentPresence
ADS_VehicleProfile.resolveComponentPresence = function(vehicle, id, applicable)
    if vehicle == disabled and id == "implementToolBearings" then return false end
    return resolvePresence(vehicle, id, applicable)
end
assert(SP.getLubricationPointOffset(disabled, BEARING) == nil, "component opt-out also suppresses its marker")
ADS_VehicleProfile.resolveComponentPresence = resolvePresence
local invalid = implement("cultivator", false)
invalid.i3dMappings = {adsGreaseToolBearings = {nodeId = 9999}}
local originalEntityExists = entityExists
entityExists = function(node) return nodes[node] ~= nil end
assert(SP.getLubricationPointOffset(invalid, BEARING) == nil, "invalid mapping cannot create a grease point")
entityExists = originalEntityExists

local custom = implement("roller", false)
custom.i3dMappings = {adsGreaseToolBearings = {nodeId = 3}}
assert(SP.getLubricationPointOffset(custom, BEARING).node == 3, "explicit mapping takes priority")

dofile("scripts/items/ADS_HandTools.lua")
local toolSpec = "spec_ADS_TEST.adsHandTools"
local player = {
    rootNode = 10, farmId = 1,
    getPosition = function() return x, y, z end
}
ADS_Workshop = {hasServicePartner = function() return false end}
ToolType = {UNDEFINED = 0}
g_fillTypeManager = {getFillTypeNameByIndex = function() return "ADS_GREASE_ORIGINAL" end}
local item = {
    grams = 100,
    getFillUnitFillLevel = function(self) return self.grams end,
    getFillUnitCapacity = function() return 400 end,
    getFillUnitFillType = function() return 102 end,
    getOwnerFarmId = function() return 1 end,
    addFillUnitFillLevel = function(self, _, _, delta) self.grams = self.grams + delta end
}
local tool = {
    isServer = true, [toolSpec] = {toolKind = "greaseGun"},
    getCarryingPlayer = function() return player end,
    getIsHeld = function() return true end,
    getCanisterVehicle = function() return item end,
    raiseActive = function() end,
    raiseDirtyFlags = function() end
}
local gun = adsHandTools
local stroke = ADS_Config.HAND_TOOLS.GREASE_STROKE_GRAMS
local config = ADS_Config.HAND_TOOLS.GREASE_USE
assert(ADS_Consumables.getLubricationLevel(cultivator, {BEARING}) == 1)
assert(not ADS_Consumables.canAcceptGrease(cultivator, {BEARING}, "PREMIUM"),
    "full point rejects same grease type")
assert(ADS_Consumables.canAcceptGrease(cultivator, {BEARING}, "ORIGINAL"),
    "full point accepts another grease type to purge old grease")
local bearingState = ADS_Consumables.getConsumableState(cultivator, BEARING)
bearingState.level = 0.20
assert(ADS_Consumables.getLubricationLevel(cultivator, {BEARING}) == 0.20)
assert(ADS_Consumables.canAcceptGrease(cultivator, {BEARING}, "PREMIUM"))

g_fillTypeManager.getFillTypeNameByIndex = function() return "ADS_GREASE_PREMIUM" end
player.farmId = 2
assert(not gun.setGreaseGunActiveServer(tool, true, cultivator, BEARING), "another farm has no access")
player.farmId = 1
assert(gun.setGreaseGunActiveServer(tool, true, cultivator, BEARING))
gun.onUpdate(tool, config.CONNECT_MS - 1)
assert(item.grams == 100)
local expectedPointGrams = ADS_Consumables.getLubricationPointGrams(cultivator, BEARING)
local expectedStrokeGrams = gun.getGreaseStrokeGrams(expectedPointGrams)
gun.onUpdate(tool, config.STROKE_INTERVAL_MS)
assert(math.abs(item.grams - (100 - expectedStrokeGrams)) < 1e-6 and tool[toolSpec].serverGreaseUse ~= nil,
    "first stroke fills partially and stays attached while point is below full")
gun.onUpdate(tool, config.STROKE_INTERVAL_MS * 10)
assert(ADS_Consumables.getLubricationLevel(cultivator, {BEARING}) == 1 and tool[toolSpec].serverGreaseUse == nil,
    "holding pumps until full and disconnects cleanly")
assert(not ADS_Consumables.canAcceptGrease(cultivator, {BEARING}, "PREMIUM"))
assert(tool[toolSpec].greaseStrokeCount >= 2 and tool[toolSpec].greaseLevel == 1)

-- Purging full PREMIUM point with ORIGINAL grease replaces old grease over strokes.
g_fillTypeManager.getFillTypeNameByIndex = function() return "ADS_GREASE_ORIGINAL" end
item.grams = 400
assert(ADS_Consumables.canAcceptGrease(cultivator, {BEARING}, "ORIGINAL"))
assert(gun.setGreaseGunActiveServer(tool, true, cultivator, BEARING))
gun.onUpdate(tool, config.CONNECT_MS)
gun.onUpdate(tool, config.STROKE_INTERVAL_MS * 20)
assert(ADS_Consumables.getGreaseTier(cultivator, BEARING) == "ORIGINAL" and item.grams < 400)

local loader = implement("none", false)
loader.size = {width = 2.5, height = 1.8, length = 3, lengthOffset = 1.15}
local loaderSpec = loader.spec_AdvancedDamageSystemImplement
loaderSpec.implementCapabilities.isTractorFrontLoader = true
loaderSpec.frontLoaderPivotTool = {node = 2, delayedNode = 19}
local marker = SP.getLubricationPointOffset(loader, JOINT)
local greaseConfig = ADS_Config.SERVICE_POINTS.IMPLEMENT_GREASE
assert(marker.node == 18 and math.abs(marker[2] - 1.6 - greaseConfig.MARKER_HEIGHT_OFFSET) < 1e-6
    and math.abs(marker[3] + 0.15) < 1e-6, "loader marker uses the visual boom pivot in its frame")
assert(math.abs(marker[1] - greaseConfig.FRONT_LOADER_HINGE_MAX_HALF_WIDTH - greaseConfig.HINGE_SIDE_OFFSET) < 1e-6,
    "the wide size box does not push a centered boom marker past the hinge")
local _, _, beforeShiftZ = SP.getOffsetPosition(loader, marker)
nodes[18].z = nodes[18].z + 0.2
local _, _, afterShiftZ = SP.getOffsetPosition(loader, marker)
assert(math.abs(afterShiftZ - beforeShiftZ - 0.2) < 1e-6, "the marker stays on the mounting frame")
assert(SP.getLubricationPointOffset(loader, BEARING) == nil, "loader has only the boom point")
do
    local oldMaintenance = ADS_Maintenance
    ADS_Maintenance = {getInspectionZones = function(target)
        assert(target == loader)
        return {{id = "workEquipment", definition = {}}}
    end}
    local zone = assert(SP.getInspectionZoneOffset(loader, "workEquipment"), "detached boom has a wrench marker")
    assert(zone.node == marker.node and zone[2] ~= marker[2], "inspection follows the hinge clear of its grease point")
    loader.getAttacherVehicle = function() return cultivator end
    assert(SP.getInspectionZoneOffset(loader, "workEquipment") == zone, "mounting keeps the marker on the loader")
    loaderSpec.isExcludedByPlayer = true
    assert(SP.getInspectionZoneOffset(loader, "workEquipment") == nil, "excluded loaders have no wrench marker")
    loaderSpec.isExcludedByPlayer, loader.getAttacherVehicle = false, nil
    ADS_Maintenance = oldMaintenance
end
local savedOverrides = ADS_ServicePointOverrides
ADS_ServicePointOverrides = {
    pointId = function(family, key, role) return family .. "/" .. key .. "/" .. role end,
    resolve = function(target, id, base, defaultsOnly)
        assert((target == loader and id == "grease/implementJointLubrication/marker")
            or (target == cultivator and id == "grease/implementBearingLubrication/marker"))
        if defaultsOnly then return base end
        return {base[1] + 0.1, base[2], base[3], node = base.node}
    end
}
local editorDefault = SP.getEditableOffset(loader, "grease/implementJointLubrication/marker")
assert(editorDefault == marker, "the editor validates the native boom anchor")
local editableMark, editableReach = SP.getInspectionPointOffset(loader, JOINT)
assert(math.abs(editableMark[1] - marker[1] - 0.1) < 1e-6 and editableReach == editableMark,
    "editing the grease point moves the inspection marker and its reach together")
local baseBearing = SP.getEditableOffset(cultivator, "grease/implementBearingLubrication/marker")
local movedBearing, movedReach = SP.getLubricationPointOffset(cultivator, BEARING)
assert(movedBearing == movedReach and movedBearing.node == baseBearing.node
    and math.abs(movedBearing[1] - baseBearing[1] - 0.1) < 1e-6,
    "tillage bearing edits move the gun target and reach on the same roller support")
ADS_ServicePointOverrides = savedOverrides
x, y, z = SP.getOffsetPosition(loader, marker)
local loaderGrease = ADS_Consumables.getConsumableState(loader, JOINT)
loaderGrease.level = 0.35
local gramsBefore = item.grams
assert(gun.applyGreaseServer(tool, loader, JOINT), "the existing gun services the detached loader joint")
assert(item.grams < gramsBefore and loaderGrease.level > 0.35, "a real stroke uses grease and fills the loader")
assert(ADS_Consumables.getLubricationPointsName({JOINT}, loader) == "loader", "loader uses the usual boom action text")
local savedHud = ADS_ServicePointHud
ADS_ServicePointHud = {getRemainingPreShiftPointCount = function(vehicle)
    assert(vehicle == loader)
    return 1
end}
assert(ADS_Consumables.startFieldVisualInspectionProcess(loader), "detached loader also supports hidden points")
assert(ADS_Consumables.getFieldVisualInspection(loader).duration == ADS_Config.CONSUMABLES.PRESHIFT_INSPECTION_POINT_MS,
    "hidden pre-shift inspection takes one point interval")
ADS_ServicePointHud = savedHud

-- Pump on the server and deliver one update to two separate client objects.
do
    dofile("scripts/ADS_Utils.lua")
    Class = function(class) return {__index = class} end
    MessageDialog = {}
    ADS_ConsumableTooltip = {COLORS = {}}
    g_i18n = {getText = function(_, key) return key end}
    dofile("gui/dialogs/ADS_InspectionDialog.lua")

    AttacherJoints = {JOINTTYPE_ATTACHABLEFRONTLOADER = 5}
    local joint = {jointType = AttacherJoints.JOINTTYPE_ATTACHABLEFRONTLOADER}
    local function mount(boom)
        local tractor = {
            spec_AdvancedDamageSystem = {},
            spec_attacherJoints = {attacherJoints = {joint}, attachedImplements = {{jointDescIndex = 1, object = boom}}}
        }
        boom.getAttacherVehicle = function() return tractor end
        return tractor
    end
    local function makeClient(mounted)
        local boom = implement("none", false)
        boom.isServer, boom.isClient = false, true
        boom.spec_AdvancedDamageSystemImplement.implementCapabilities.isTractorFrontLoader = true
        local row = {consumableKey = JOINT, greaseOwner = boom}
        local list = {reloads = 0, reloadData = function(self) self.reloads = self.reloads + 1 end}
        local dialog = {vehicle = mounted and mount(boom) or boom, isDialogOpen = true,
            lubricationList = list, lubricationData = {row}}
        return boom, dialog, row
    end
    streamWriteBool = function(stream, value) table.insert(stream, value); return value end
    streamWriteFloat32 = function(stream, value) table.insert(stream, value) end
    streamReadBool = function(stream) stream.index = stream.index + 1; return stream[stream.index] end
    streamReadFloat32 = streamReadBool
    bitAND = function(mask, flag) return mask == flag and flag or 0 end

    loaderSpec.adsDirtyFlag_consumables = 4
    loader.raiseDirtyFlags = function(self, flag) self.lastRaisedFlag = flag end
    local connection = {}
    g_currentMission = {connectionsToPlayer = {[connection] = player}}
    for _, mounted in ipairs({true, false}) do
        if mounted then mount(loader) else loader.getAttacherVehicle = nil end
        local first, firstDialog, firstRow = makeClient(mounted)
        local second, secondDialog, secondRow = makeClient(mounted)
        loaderGrease.level = 0.49
        ADS_Consumables.initializeImplementSyncState(loader)
        local initial = {index = 0}
        ADS_Consumables.writeImplementStream(loader, initial)
        ADS_Consumables.readImplementStream(first, initial)
        initial.index = 0
        ADS_Consumables.readImplementStream(second, initial)
        firstRow.conditionStatusKey = SP.getLubricationCondition(0.49)
        secondRow.conditionStatusKey = firstRow.conditionStatusKey
        firstRow.tierBadge = ADS_Utils.getTierBadge("grease", loaderGrease.tier)
        secondRow.tierBadge = firstRow.tierBadge

        assert(not gun.applyGreaseServer(tool, loader, JOINT, {}), "another connection cannot use the gun")
        loader.lastRaisedFlag = nil
        item.grams = 400
        ADS_InspectionDialog.INSTANCE = nil
        assert(gun.applyGreaseServer(tool, loader, JOINT, connection), "owner pumps grease on the server")
        assert(loader.lastRaisedFlag == loaderSpec.adsDirtyFlag_consumables and item.grams < 400,
            "server applies the dose and marks the loader consumables for sync")
        local expectedCondition = SP.getLubricationCondition(loaderGrease.level)
        assert(expectedCondition ~= firstRow.conditionStatusKey, "the stroke crosses a visible condition threshold")
        local update = {index = 0}
        ADS_Consumables.writeImplementUpdateStream(loader, update, loader.lastRaisedFlag)
        local function receive(boom, report, row)
            ADS_InspectionDialog.INSTANCE = report
            update.index = 0
            ADS_Consumables.readImplementUpdateStream(boom, update)
            assert(update.index == #update, "client consumes the complete grease update")
            local grease = ADS_Consumables.getConsumableState(boom, JOINT)
            assert(grease.level == loaderGrease.level and grease.tier == loaderGrease.tier,
                "client sees the authoritative grease level and tier")
            assert(row.conditionStatusKey == expectedCondition
                and report.lubricationList.reloads == 1, "an open report refreshes the loader grease row")
            update.index = 0
            ADS_Consumables.readImplementUpdateStream(boom, update)
            assert(report.lubricationList.reloads == 1, "unchanged readings do not reload the report")
        end
        receive(first, firstDialog, firstRow)
        receive(second, secondDialog, secondRow)
    end
    ADS_InspectionDialog.INSTANCE = nil
end

local customLoader = implement("none", false)
local customSpec = customLoader.spec_AdvancedDamageSystemImplement
customSpec.implementCapabilities.isTractorFrontLoader = true
customSpec.frontLoaderPivotTool = {node = 2, delayedNode = 0}
local offsetPivot = SP.getLubricationPointOffset(customLoader, JOINT)
assert(math.abs(offsetPivot[1] - nodes[2].x - greaseConfig.HINGE_SIDE_OFFSET) < 1e-6,
    "a model with an off-center pivot uses its actual lateral position")
local authoredLoader = implement("none", false)
authoredLoader.spec_AdvancedDamageSystemImplement.implementCapabilities.isTractorFrontLoader = true
authoredLoader.i3dMappings = {adsGreaseFrameJoints = {nodeId = 19}}
local authored = SP.getLubricationPointOffset(authoredLoader, JOINT)
assert(authored.node == 19 and authored[1] == 0 and authored[2] == 0 and authored[3] == 0,
    "an authored grease point takes priority over the automatic offset")
print("ADS_ImplementGreasePointsTest: PASS")


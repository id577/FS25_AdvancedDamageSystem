"""FD-200 and OD-65 factory designs, model mapping and the FD-200 Construction handoff."""

from pathlib import Path
import xml.etree.ElementTree as ET

from lupa.lua51 import LuaRuntime


ROOT = Path(__file__).resolve().parents[1]
VEHICLE_XML = "objects/oilDispenser/oilDispenser.xml"
PLACEMENT_XML = "objects/oilDispenser/oilDispenser_placeable.xml"
PLACEMENT_TYPE = "adsOilDispenserPlacement"
PLACEMENT_CONFIG = "adsOilDispenserBattery"
PLACEMENT_SCRIPT = "scripts/items/ADS_OilDispenserPlacement.lua"

vehicle = ET.parse(ROOT / VEHICLE_XML).getroot()
placeable = ET.parse(ROOT / PLACEMENT_XML).getroot()
descriptor = ET.parse(ROOT / "modDesc.xml").getroot()
designs = vehicle.find("designConfigurations")
construction_options = placeable.find(PLACEMENT_CONFIG + "Configurations")

assert len(designs) == len(construction_options) == 2
assert designs.get("title") == construction_options.get("title")
for design, option in zip(designs, construction_options):
    assert design.attrib == option.attrib, "Shop and Construction must agree on each design"
standard, battery = designs
assert standard.get("saveId") == "STANDARD" and standard.get("isDefault") == "true"
assert battery.get("saveId") == "BATTERY" and battery.get("isDefault") != "true"
assert standard.find("component") is None
frame = vehicle.find("base/components/component")
kit_mass = battery.find("component")
assert frame.get("mass") == "70"
assert kit_mass.get("node") == "oilDispenser" and kit_mass.get("additionalMass") == "18"
frame_x, frame_y, frame_z = map(float, frame.get("centerOfMass").split())
kit_x, kit_y, kit_z = map(float, kit_mass.get("additionalMassOffset").split())
# The drum shares the frame's centre even when full. Pushing it towards
# the single rear caster reduces the lateral support in both directions.
assert kit_x == frame_x == 0 and kit_z == frame_z
assert 0 < kit_y < frame_y
assert vehicle.find(".//fillUnit[@capacity='200']").get("updateMass") == "true"

drain = ET.parse(ROOT / "objects/oilDrainCart/oilDrainCart.xml").getroot()
drain_designs = drain.find("designConfigurations")
assert drain.findtext("storeData/price") == "750"
assert drain_designs.get("title") == designs.get("title")
assert [option.get("saveId") for option in drain_designs] == ["STANDARD", "BATTERY"]
assert [int(option.get("price")) for option in drain_designs] == [0, 225]
assert drain_designs[0].get("isDefault") == "true" and drain_designs[0].find("component") is None
# Capacity is a separate native selector, preserving fill unit 1 and its original save ID.
tanks = drain.findall("fillUnit/fillUnitConfigurations/fillUnitConfiguration")
assert [o.get("saveId", "1") for o in tanks] == ["1", "EXTENDED"]
assert tanks[0].get("isDefault") == "true" and tanks[0].find("component") is None
assert tanks[1].find("component").get("node") == "oilDrainCart"
assert float(tanks[1].find("component").get("additionalMass")) > 0
for option, capacity, visible in zip(tanks, (65, 90), ("false", "true")):
    assert option.find("objectChange").attrib == {"node": "odTank", "visibilityActive": visible}
    unit, = option.findall("fillUnits/fillUnit")
    assert int(unit.get("capacity")) == capacity and unit.get("synchronizeFullFillLevel") == "true"
    assert unit.get("fillTypes") == "ADS_USED_OIL ADS_USED_COOLANT"
    assert unit.find("fillRootNode").get("node") == "oilCatchArea"
    name = unit.find("fillLevelAnimation").get("name")
    parts = drain.findall(f"animations/animation[@name='{name}']/part[@node='oilLevel']")
    rise = next(part for part in parts if part.get("startTrans"))
    reveal = next(part for part in parts if part.get("endVisibility") == "true")
    assert reveal.get("startVisibility") == "false" and reveal.get("startTime") == rise.get("startTime")
    assert abs(float(rise.get("startTime")) / float(rise.get("endTime")) * capacity - (capacity - 65)) < 0.001
    assert rise.get("endTrans") == "0 0.204 0"
drain_frame = drain.find("base/components/component")
drain_kit = drain_designs[1].find("component")
assert drain_frame.get("mass") == "45" and drain_kit.get("additionalMass") == "6"
assert drain_kit.get("additionalMassOffset") == drain_frame.get("centerOfMass")
assert drain.find(f"i3dMappings/i3dMapping[@id='{drain_kit.get('node')}']").get("node") == "0>"


def check_pump_model(vehicle, prefix):
    for option, visible in zip(vehicle.find("designConfigurations"), ("false", "true")):
        assert option.find("objectChange").attrib == {"node": prefix, "visibilityActive": visible}
    asset = ET.parse(ROOT / vehicle.findtext("base/filename")).getroot()
    node_path = vehicle.find(f"i3dMappings/i3dMapping[@id='{prefix}']").get("node")
    component_index, _, child_path = node_path.partition(">")
    node = asset.find("Scene")[int(component_index)]
    for index in child_path.split("|"):
        node = node[int(index)]
    assert node.get("name") == prefix and node.get("visibility") == "false"
    reference = node.find("ReferenceNode")
    assert reference.get("referenceRuntimeLoaded") == "true"
    kit_file = asset.find(f"Files/File[@fileId='{reference.get('referenceId')}']")
    kit_path = (ROOT / vehicle.findtext("base/filename")).parent / kit_file.get("filename")
    kit = ET.parse(kit_path).getroot()
    assert (kit_path.parent / kit.find("Shapes").get("externalShapesFile")).stat().st_size > 0
    kit_mapping = vehicle.find(f"i3dMappings/i3dMapping[@id='{prefix}Kit']")
    assert kit_mapping.get("node") == node_path + "|0|0"
    frame = kit.find("Scene")[0][0]
    assert frame.get("name") == prefix + "Kit"
    steel = frame.get("materialIds").split(",")[0]
    assert kit.find(f"Materials/Material[@materialId='{steel}']/CustomParameter[@name='colorScale']") is not None
    for suffix in ("Segment1", "Segment2", "Segment3", "Segment4", "Charging", "Full"):
        led = kit.find(f"Scene//Shape[@name='{prefix}{suffix}']")
        assert led.get("visibility") == "false"
        material = kit.find(f"Materials/Material[@materialId='{led.get('materialIds')}']")
        assert max(map(float, material.get("emissiveColor").split()[:3])) > 0
    if prefix == "odBattery":
        # The extra clearance check extends the automatic slide only on this design.
        assert vehicle.find("i3dMappings/i3dMapping[@id='odBatteryProbe']").get("node") == node_path + "|1"
        assert node[1].get("name") == "odBatteryProbe"


check_pump_model(vehicle, "fdBattery")
check_pump_model(drain, "odBattery")

locales = list((ROOT / "translations").glob("l10n_*.xml"))
assert len(locales) == 16
for locale in locales:
    texts = ET.parse(locale)
    for key in (tanks[0].get("name"), tanks[1].get("name"),
                designs.get("title"), standard.get("name"), battery.get("name"), "$l10n_ads_pump_batteryEmpty",
                "$l10n_ads_drainCart_batteryEmpty", "$l10n_ads_drainCart_batteryRecovering",
                "$l10n_ads_tutorial_drain_cart_battery_message", "$l10n_ads_tutorial_drain_cart_battery_title"):
        matches = texts.findall(f".//text[@name='{key[6:]}']")
        assert len(matches) == 1 and matches[0].get("text", "").strip(), (locale, key)

entries = [n.get("xmlFilename") for n in descriptor.findall("storeItems/storeItem")
           if n.get("xmlFilename").startswith("objects/oilDispenser/")]
assert set(entries) == {VEHICLE_XML, PLACEMENT_XML, "objects/oilDispenser/oilGun.xml"} and len(entries) == 3
assert vehicle.findtext("storeData/price") == placeable.findtext("storeData/price") == "2200"
assert [int(option.get("price")) for option in construction_options] == [0, 500]
spawn_entry = placeable.find("placeableVehicle/vehicle")
assert spawn_entry.get("xmlFilename") == VEHICLE_XML
assert placeable.find("i3dMappings/i3dMapping[@id='" + spawn_entry.get("linkNode") + "']") is not None
assert placeable.get("type") == PLACEMENT_TYPE
placement_type = descriptor.find(f"placeableTypes/type[@name='{PLACEMENT_TYPE}']")
assert placement_type.get("parent") == "placeable"
assert [s.get("name") for s in placement_type.findall("specialization")] == ["placement", PLACEMENT_TYPE]
placement_specialization = descriptor.find(f"placeableSpecializations/specialization[@name='{PLACEMENT_TYPE}']")
assert placement_specialization.get("filename") == PLACEMENT_SCRIPT


# Exercise allocation, selection and native load handoff with the real Lua 5.1 module.
lua = LuaRuntime(unpack_returned_tuples=True)
lua.globals().vehicleFilename = VEHICLE_XML
lua.globals().placeableFilename = PLACEMENT_XML
lua.globals().configurationName = PLACEMENT_CONFIG
lua.globals().saveIds = lua.table_from([option.get("saveId") for option in construction_options])
lua.execute('''
local function noOp() end
PlaceablePropertyState = {CONSTRUCTION_PREVIEW = 1}
VehiclePropertyState = {SHOP_CONFIG = 2, OWNED = 3}
PlaceableConfigurationItem = {}
g_i18n = {getText = function(_, key) return key end}
g_placeableConfigurationManager = {addConfigurationType = function(_, name, title, path, itemClass)
    assert(name == configurationName and title == "configuration_design")
    assert(path == nil and itemClass == PlaceableConfigurationItem)
end}
PlaceableVehicle = {
    registerOverwrittenFunctions = noOp,
    onFinalizePlacement = noOp,
    onDelete = function(placeable)
        assert(placeable.spec_vehicle ~= nil)
        placeable.deleted = true
    end,
    onFinishLoadingVehicle = noOp
}
ConfigurationUtil = {
    getSaveIdByConfigId = function(filename, configName, option)
        assert(filename == placeableFilename and configName == configurationName)
        return saveIds[option]
    end,
    getConfigIdBySaveId = function(filename, configName, saveId)
        assert(filename == vehicleFilename and configName == "design")
        for index, value in ipairs(saveIds) do
            if saveId == value then return index end
        end
    end
}
function getWorldTranslation(node)
    assert(node == 42)
    return 1, 2, 3
end
function getWorldRotation(node)
    assert(node == 42)
    return 0.1, 0.2, 0.3
end
VehicleLoadingData = {new = function()
    return {
        setFilename = function(_, filename) assert(filename == vehicleFilename) end,
        setPosition = function(_, x, y, z) assert(x == 1 and y == 2 and z == 3) end,
        setRotation = function(_, rx, ry, rz) assert(rx == 0.1 and ry == 0.2 and rz == 0.3) end,
        setPropertyState = function(self, state) self.state = state end,
        setIsRegistered = function(_, registered) assert(registered == false) end,
        setConfigurations = function(self, configs) self.design = configs.design end,
        load = function(self, callback, placeable, args)
            assert(callback == PlaceableVehicle.onFinishLoadingVehicle)
            assert(args == placeable.spec_vehicle.vehicles[1])
            assert(args.linkNode == 42 and args.filename == vehicleFilename and args.loadingTask == 123)
            assert(placeable.started == nil)
            placeable.started = self
        end
    }
end}
xmlFile = {getValue = function(_, key)
    if key == "placeable.placeableVehicle.vehicle(0)#xmlFilename" then return vehicleFilename end
    if key == "placeable.placeableVehicle.vehicle(0)#linkNode" then return 42 end
    error("Unexpected XML read: " .. key)
end}
''')
lua.execute((ROOT / PLACEMENT_SCRIPT).read_text(encoding="utf-8"), name="@" + PLACEMENT_SCRIPT)
lua.execute('''
local placement = ADS_OilDispenserPlacement
placement.initSpecialization()
assert(placement.registerOverwrittenFunctions == PlaceableVehicle.registerOverwrittenFunctions)
assert(placement.onFinalizePlacement == PlaceableVehicle.onFinalizePlacement)
placement.onDelete({})  -- Preview cancelled before onLoad.

local function check(isServer, isPreview, selection, expectedState, expectedDesign)
    local object = {
        isServer = isServer,
        propertyState = isPreview and PlaceablePropertyState.CONSTRUCTION_PREVIEW or 0,
        configurations = {[configurationName] = selection},
        configFileName = placeableFilename,
        xmlFile = xmlFile,
        createLoadingTask = function() return 123 end
    }
    placement.onLoad(object)
    if expectedState == nil then
        assert(object.started == nil and #object.spec_vehicle.vehicles == 0)
    else
        assert(object.started.state == expectedState and object.started.design == expectedDesign)
    end
    placement.onDelete(object)
    assert(object.deleted == true)
end

check(false, false, 2, nil, nil)
check(false, true, 1, VehiclePropertyState.SHOP_CONFIG, 1)
check(false, true, 2, VehiclePropertyState.SHOP_CONFIG, 2)
check(true, false, nil, VehiclePropertyState.OWNED, nil)
check(true, false, 1, VehiclePropertyState.OWNED, 1)
check(true, false, 2, VehiclePropertyState.OWNED, 2)
''')

print("Oil dispenser factory designs, mass and Construction configuration handoff OK")

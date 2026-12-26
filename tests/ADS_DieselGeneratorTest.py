"""DG7500 shop, fuel, sound, push rig and FC20 retail/hand asset contracts."""
from math import isclose
from pathlib import Path
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
path = "objects/dieselGenerator/dieselGenerator.xml"
desc = ET.parse(ROOT / "modDesc.xml")
cart = ET.parse(ROOT / path).getroot()
assert len(desc.findall(f'storeItems/storeItem[@xmlFilename="{path}"]')) == 1
vehicle = desc.find(f'vehicleTypes/type[@name="{cart.get("type")}"]')
assert vehicle.get("parent") == "baseDrivable"
specs = {spec.get("name") for spec in vehicle.findall("specialization")}
assert {"pushHandTool", "adsPushCart", "adsDieselGenerator"} <= specs
assert "adsMainsCord" not in specs
tank, = cart.findall("fillUnit/fillUnitConfigurations/fillUnitConfiguration/fillUnits/fillUnit")
assert tank.get("fillTypes") == "DIESEL" and tank.get("capacity") == "18"
assert tank.get("synchronizeFullFillLevel") == "true" and tank.get("showOnInfoHud") == "false"
assert tank.get("startFillLevel", "0") == "0" and not cart.findall("motorized//consumer")
can, hand = [ET.parse(ROOT / f"objects/dieselCan20/dieselCan20{suffix}.xml") for suffix in ("", "Hand")]
for suffix, item in (("", can), ("Hand", hand)):
    filename = f"objects/dieselCan20/dieselCan20{suffix}.xml"
    assert len(desc.findall(f'storeItems/storeItem[@xmlFilename="{filename}"]')) == 1
    assert item.findtext("storeData/showInStore", "true") == ("false" if suffix else "true")
    assert item.getroot().get("type") == "adsCanister"
    assert (ROOT / item.findtext("storeData/image")).is_file()
    assert (ROOT / item.findtext("base/filename")).is_file()
    assert {"bodyDiesel", "pourSpout", "capHinge", "tapeLabel"} <= {
        node.get("id") for node in item.findall("i3dMappings/i3dMapping")
    }
units, = can.findall("fillUnit/fillUnitConfigurations/fillUnitConfiguration/fillUnits")
assert units.get("removeVehicleIfEmpty") == "false"
unit, = units.findall("fillUnit")
assert unit.get("startFillType") == "DIESEL" and unit.get("startFillLevel") == unit.get("capacity") == "20"
# A pump can fill the standing can. Only the held tool can dispense fuel.
scene = ET.parse(ROOT / can.findtext("base/filename")).find("Scene")
def can_node(mapping):
    component, children = can.find(f"i3dMappings/i3dMapping[@id='{mapping}']").get("node").split(">")
    node = scene[int(component)]
    for index in children.split("|"):
        node = node[int(index)]
    return node

receiver = can_node(unit.find("exactFillRootNode").get("node"))
assert receiver.get("compoundChild") == "true"
assert receiver.get("collisionFilterGroup") == "0x40000000" and receiver.get("collisionFilterMask") == "0x20000000"
assert can.find("fillTriggerVehicle") is None and scene.find(".//Shape[@name='fillTrigger']") is None
colors = can.findall("baseColorConfigurations/baseColorConfiguration")
assert len(colors) > 1 and [c.get("saveId") for c in colors if c.get("isDefault") == "true"] == ["GRAPHITE"]
assert can.find("baseColorConfigurations/material").get("materialSlotName") == "dieselCan20Paint"
clips = ET.parse(ROOT / "sounds/ads_sounds.xml")
for part, loops in (("Start", "1"), ("Run", "0"), ("Stop", "1")):
    sample = clips.find(f"dieselGenerator{part}")
    assert sample.get("loops") == loops and sample.get("linkNode") == "0"
    assert (ROOT / sample.get("file")).read_bytes().startswith(b"OggS")
for part in ("SwitchOn", "SwitchOff"):
    sample = clips.find(f"dieselGenerator{part}")
    assert sample.get("loops") == "1" and sample.get("linkNode") == "starterKey"
    assert (ROOT / sample.get("file")).read_bytes().startswith(b"OggS")
assert cart.findtext("storeData/category") == "adsVehicleMaintenance"
assert cart.findtext("storeData/showInStore", "true") == "true"
assert int(cart.findtext("storeData/price")) > 0
assert cart.find("enterable").get("isTabbable") == "false"
assert cart.findtext("base/showInVehicleMenu") == "false"
sound = cart.find("adsPushCart").get("soundId")
assert f'id = "{sound}"' in (ROOT / "scripts/core/ADS_Audio.lua").read_text(encoding="utf-8")
for language in (ROOT / "translations").glob("l10n_*.xml"):
    texts = ET.parse(language)
    for key in ("ads_diesel_generator_function", "ads_dieselCan20_function", "ads_dieselCan20_name",
                "ads_canister_fill_generator", "ads_generator_start", "ads_generator_stop", "ads_generator_empty",
                "ads_generator_load", "ads_unit_kilowatt", "ads_generator_runtime", "ads_generator_overload",
                "ads_report_system_condition_consumption", "ads_hud_fuel_unit_hour", "ads_hud_fuel_unavailable",
                "ads_ws_hours_unit", "ads_ws_minutes_unit"):
        entries = texts.findall(f'texts/text[@name="{key}"]')
        assert len(entries) == 1 and entries[0].get("text"), (language, key)


def load_component(filename):
    scene = ET.parse(filename)
    assert (filename.parent / scene.find("Shapes").get("externalShapesFile")).is_file()
    files = {f.get("fileId"): filename.parent / f.get("filename") for f in scene.findall("Files/File")}
    assert all(f.is_file() for f in files.values())
    component, = scene.find("Scene")
    for ref in component.iter("ReferenceNode"):
        assert ref.get("referenceRuntimeLoaded") == "true"
        # A runtime reference takes the place of the referenced scene's single root.
        ref.extend(load_component(files[ref.get("referenceId")]))
    return component


root = load_component(ROOT / cart.findtext("base/filename"))
assert root.get("dynamic") == root.get("compound") == root.get("nonRenderable") == "true"
nodes = {}
for mapping in cart.findall("i3dMappings/i3dMapping"):
    name = mapping.get("id")
    component, indices = mapping.get("node").split(">")
    assert component == "0" and name not in nodes
    node = root
    for index in indices.split("|"):
        node = node[int(index)]
    assert node.get("name") == name, (name, node.get("name"))
    nodes[name] = node

assert {"fuelCap", "starterKey", "plugMount", "plugMount_2", "outletLid", "outletLid_2"} <= nodes.keys()
assert (ROOT / "images/icons/service/portableEquipment/generatorSwitch.dds").is_file()
assert (ROOT / "images/icons/service/consumables/diesel.dds").is_file()

for element in cart.iter():
    for key in ("node", "node1", "node2", "targetNode", "playerNode", "rotateNode", "repr", "driveNode"):
        if key in element.attrib and element.tag != "i3dMapping":
            assert element.get(key) in nodes, (element.tag, key)
for belt in cart.findall("tensionBeltObject/meshNodes/meshNode"):
    shape = nodes[belt.get("node")]
    assert shape.tag == "Shape" and shape.get("nonRenderable") == "true" and shape.get("collision") == "false"


def translation(node):
    return tuple(map(float, node.get("translation", "0 0 0").split()))


assert translation(nodes["exhaustOutlet"]) == (0.198, 0.493, -0.2485)
assert nodes["exhaustOutlet"].get("rotation") == "-90 0 0"


# The engine overwrites pivot rotations. Keep the mesh alignment below those pivots.
wheels = cart.findall("wheels/wheelConfigurations/wheelConfiguration/wheels/wheel")
assert len(wheels) == 4
axles = cart.find("pushHandTool/wheels")
front = set(map(int, axles.get("front").split()))
back = set(map(int, axles.get("back").split()))
assert len(front) == len(back) == 2 and front | back == {1, 2, 3, 4}
centres = set()
for i, wheel in enumerate(wheels, 1):
    physics = wheel.find("physics")
    pivot = nodes[physics.get("repr")]
    drive = nodes[physics.get("driveNode", physics.get("repr"))]
    assert pivot.get("rotation") is None and drive.get("rotation") is None
    x, y, z = translation(pivot)
    if i in front:
        assert drive in list(pivot) and float(physics.get("rotSpeed")) > 0
        dx, dy, dz = translation(drive)
        x, y, z = x + dx, y + dy, z + dz
    else:
        assert float(physics.get("rotSpeed")) == 0
    assert (x > 0) == (wheel.get("isLeft") == "true")
    assert (z > 0) == (i in front)
    assert isclose(y, float(physics.get("radius")), abs_tol=1e-6)
    centres.add((x, z))
assert len(centres) == 4
assert translation(nodes["player"])[2] < translation(nodes["handTargets"])[2] < min(z for x, z in centres)
assert {t.get("ikChain") for t in cart.findall("pushHandTool/ikChains/target")} == {"leftArm", "rightArm"}
for part in cart.findall("animations/animation[@name='enterAnimation']/part"):
    assert tuple(map(float, part.get("startTrans").split())) == translation(nodes[part.get("node")])

print(f"DG7500 shop and push rig passed, {len(nodes)} mappings resolved")

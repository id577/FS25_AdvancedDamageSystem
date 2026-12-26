"""Verify the asset contract shared by portable heaters and ADS_MainsCord."""

from pathlib import Path
import math
import xml.etree.ElementTree as ET


ROOT = Path(__file__).resolve().parents[1]
ASSETS = ROOT / "objects" / "roomHeaters"


def resolve(scene, mapping):
    root, children = mapping.split(">")
    node = scene[int(root)]
    for index in children.split("|") if children else ():
        node = node[int(index)]
    return node


def visible_meshes(asset, node):
    """Follow I3D references exactly where they enter the stored cord."""
    for child in node.iter():
        if child.tag == "Shape" and child.get("nonRenderable") != "true":
            yield child
        if child.tag == "ReferenceNode":
            assert child.get("referenceRuntimeLoaded") == "true"
            ref = child.get("referenceId")
            entry = asset.find(f"Files/File[@fileId='{ref}']")
            reference = ET.parse(ASSETS / entry.get("filename"))
            shape_file = reference.find("Shapes").get("externalShapesFile")
            assert (ASSETS / shape_file).stat().st_size > 16
            yield from visible_meshes(reference, reference.find("Scene"))


for model, power, size, has_fan in (
    ("m03", 3, "small", True),
    ("m15", 15, "medium", True),
    ("m60", 60, "large", False),
):
    vehicle_path = ASSETS / f"{model}.xml"
    vehicle = ET.parse(vehicle_path)
    wrapper = ET.parse(ASSETS / f"{model}_placeable.xml")
    assert ROOT / wrapper.find("placeableVehicle/vehicle").get("xmlFilename") == vehicle_path

    i3d_path = ROOT / vehicle.findtext("base/filename")
    assert i3d_path == ASSETS / f"{model}.i3d"
    asset = ET.parse(i3d_path)
    scene = asset.find("Scene")
    body = scene[0]
    shape_file = asset.find("Shapes").get("externalShapesFile")
    assert (ASSETS / shape_file).stat().st_size > 16
    for entry in asset.findall("Files/File"):
        assert (ASSETS / entry.get("filename")).is_file()

    mapping = {entry.get("id"): resolve(scene, entry.get("node"))
               for entry in vehicle.findall("i3dMappings/i3dMapping")}
    for name, node in mapping.items():
        assert name == node.get("name"), (model, name, node.get("name"))

    heater = vehicle.find("roomHeater")
    assert float(heater.get("powerKW")) == power
    assert heater.get("soundId") == f"tool.roomHeater.{size}"
    pivots = {"control": "modeSelector", "thermostat": "thermostat"}
    if has_fan:
        pivots["fan"] = "impeller"
    else:
        assert heater.get("fan") is None
    for attribute, name in pivots.items():
        assert heater.get(attribute) == name
        assert mapping[name].tag == "TransformGroup" and mapping[name].find("Shape") is not None

    outlet = mapping[heater.get("outlet")]
    assert outlet.get("name") == "heaterOutlet" and outlet in body
    x, y, z = map(float, outlet.get("translation").split())
    bounds = vehicle.find("base/size")
    body_front = float(bounds.get("lengthOffset", "0")) + float(bounds.get("length")) / 2
    assert x == 0 and y > 0 and z > body_front, model

    cord_nodes = {}
    for name in ("mainsCordStored", "mainsPlugPoint", "mainsCableOutlet"):
        nodes = body.findall(f".//*[@name='{name}']")
        assert len(nodes) == 1 and nodes[0].tag == "TransformGroup", (model, name)
        cord_nodes[name] = nodes[0]
    plug = list(map(float, cord_nodes["mainsPlugPoint"].get("translation").split()))
    cable = list(map(float, cord_nodes["mainsCableOutlet"].get("translation").split()))
    assert math.dist(plug, cable) > 0.05, model
    assert cord_nodes["mainsCableOutlet"].get("rotation"), model
    meshes = {child.get("name") for child in visible_meshes(asset, cord_nodes["mainsCordStored"])}
    if model == "m60":
        assert {"coiledPowerCable", "stowedPlugHousing", "stowedPlugPins"} <= meshes
    else:
        assert "mainsCordStoredShape" in meshes

print("Portable heaters have valid heater, cord, plug, and outlet assets")

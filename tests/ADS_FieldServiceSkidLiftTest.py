"""SU-400 lifting, carrier restraint and optional cargo deck."""
from pathlib import Path
import xml.etree.ElementTree as ET


folder = Path("objects/fieldServiceSkid")
vehicle = ET.parse(folder / "fieldServiceSkid.xml")
scene = ET.parse(folder / "fieldServiceSkid.i3d").find("Scene")
vehicle_type = ET.parse("modDesc.xml").find("vehicleTypes/type[@name='adsFieldServiceSkid']")
assert vehicle_type.get("parent") == "pallet"
assert vehicle_type.find("specialization[@name='attachable']") is not None
assert len(scene) == 1 and vehicle.find("tensionBeltObject") is not None

nodes = {}
for mapping in vehicle.findall("i3dMappings/i3dMapping"):
    name = mapping.get("id")
    if name.startswith(("skidLift", "roofRack")):
        component, path = mapping.get("node").split(">")
        node = scene[int(component)]
        for index in path.split("|"):
            node = node[int(index)]
        assert node.get("name") == name, name
        nodes[name] = node

joints = vehicle.findall("attachable/inputAttacherJoints/inputAttacherJoint")
assert len(joints) == 4
anchors = [nodes[j.get("node")] for j in joints]
parents = {child: parent for parent in scene.iter() for child in parent}
assert {(parents[n].get("rotation", "0 0 0"), n.get("rotation")) for n in anchors} == {
    (yaw, turn) for yaw in ("0 0 0", "0 90 0") for turn in ("90 0 -90", "-90 0 -90")
}
assert len({n.get("translation") for n in anchors}) == 1
x, y, z = map(float, anchors[0].get("translation").split())
assert x == z == 0 and y > float(vehicle.find("base/size").get("height"))

for joint in joints:
    assert joint.get("jointType") == "bigBag"
    changes = {c.get("node"): c for c in joint.findall("objectChange")}
    for name, active in (("skidLiftSling", "true"), ("skidLiftFolded", "false")):
        change = changes[name]
        assert change.get("visibilityActive") == active
        assert change.get("visibilityInactive") == nodes[name].get("visibility", "true") != active
        shapes = nodes[name].findall(".//Shape")
        assert shapes and all(s.get("collision") == "false" for s in shapes)

# The pickup restrains the skid, while the skid independently restrains cargo.
assert vehicle_type.find("specialization[@name='tensionBelts']") is not None
standard, bare = vehicle.findall("design9Configurations/design9Configuration")
assert standard.get("isDefault") == "true" and standard.get("saveId") == "standard"
assert int(vehicle.findtext("storeData/price")) + int(standard.get("price")) == 24900
assert {c.get("node") for c in bare.findall("objectChange") if c.get("visibilityActive") == "false"} == {
    "skidCraneAssembly", "skidCraneSwitch"
}
off, on = vehicle.findall("tensionBelts/tensionBeltsConfigurations/tensionBeltsConfiguration")
assert off.get("isDefault") == "true" and off.find("tensionBelts") is None
changes = {c.get("node"): c for c in on.findall("objectChange")}
assert changes["roofRackCollision"].get("compoundChildInactive") == "false"
assert changes["roofRackCollision"].get("compoundChildActive") == "true"
assert changes["roofRackBeltTrigger"].get("rigidBodyTypeInactive") == "None"
assert nodes["roofRackCollision"].get("collisionFilterMask") == scene[0].get("collisionFilterMask")
belts = on.find("tensionBelts")
assert nodes[belts.get("activationTrigger")].get("trigger") == "true"
deck = nodes[belts.get("linkNode")]
straps = belts.findall("tensionBelt")
assert len(straps) == 3
rows = set()
for belt in straps:
    start, end = nodes[belt.get("startNode")], nodes[belt.get("endNode")]
    assert parents[start] == deck and parents[end] == start and start.get("rotation") == "0 90 0"
    x, y, z = map(float, start.get("translation").split())
    assert x < 0 and 0 < y < .04 and float(end.get("translation").split()[2]) == -2 * x
    rows.add(z)
assert len(rows) == 3

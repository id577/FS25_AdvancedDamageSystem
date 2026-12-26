"""Drum trolley DT-200 wiring: i3d mappings, the parked and pushed poses, wheels and
colliders above the ground, shared dispenser logic without a pump, paint, shop and texts."""
from pathlib import Path
import math
import re
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
XML = ROOT / "objects/drumTrolley/drumTrolley.xml"
cart = ET.parse(XML).getroot()
text = XML.read_text(encoding="utf-8")
i3d = ET.parse(ROOT / cart.findtext("base/filename")).getroot()
dispenser = ET.parse(ROOT / "objects/oilDispenser/oilDispenser.xml").getroot()
assert (ROOT / "objects/drumTrolley/drumTrolley.i3d.shapes").is_file()
assert (ROOT / cart.findtext("storeData/image")).is_file()
assert (ROOT / "images/icons/inventory/drumTrolley.dds").is_file()
KIDS = ("Shape", "TransformGroup", "Camera", "Light", "ReferenceNode")
root = i3d.find("Scene/Shape")
parents = {c: p for p in root.iter() for c in p}


def resolve(path):
    node = root
    for index in filter(None, path.partition(">")[2].split("|")):
        kids = [c for c in node if c.tag in KIDS]
        if node.tag == "ReferenceNode":  # contents of the shared drum file
            drum = ET.parse(ROOT / "objects/oilDispenser/oilDispenserDrum.i3d").getroot()
            kids = [c for c in drum.find("Scene/TransformGroup") if c.tag in KIDS]
        node = kids[int(index)]
    return node


mappings = {m.get("id"): resolve(m.get("node")) for m in cart.findall("i3dMappings/i3dMapping")}
for name, node in mappings.items():
    assert node.get("name") == name, (name, node.get("name"))
used = set(re.findall(r'\b(?:\w*[nN]ode|repr|node1|node2|labels|collision|beltDrumHull)="([A-Za-z]\w*)"', text))
missing = sorted(used - set(mappings))
assert not missing, missing
ids = [e.get("nodeId") for e in root.iter() if e.get("nodeId")]
assert len(ids) == len(set(ids))
materials = {m.get("materialId"): m for m in i3d.findall("Materials/Material")}
for shape in root.iter("Shape"):
    assert all(i in materials for i in shape.get("materialIds").split(",")), shape.get("name")

for entry in i3d.findall("Files/File"):
    if not entry.get("filename").startswith("$data"):
        assert (ROOT / "objects/drumTrolley" / entry.get("filename")).is_file(), entry.get("filename")
# The print of the nameplate is a texture: letters floating over the plate flickered.
plate = next(m for m in materials.values() if "nameplate" in m.get("name"))
assert plate.find("Texture") is not None and not any("silkscreen" in m.get("name") for m in materials.values())


# Same drum logic as the dispenser trolley, without pump, hose, gun and mains cord.
desc = ET.parse(ROOT / "modDesc.xml").getroot()
types = {t.get("name"): [s.get("name") for s in t.findall("specialization")] for t in desc.findall("vehicleTypes/type")}
assert cart.get("type") == "adsPushableDrumTrolley"
assert types[cart.get("type")] + ["adsMainsCord"] == types["adsPushableOilDispenser"]
assert cart.find("handToolHolders") is None and "hoseNode" not in cart.find("adsOilDispenser").attrib
unit, other = (x.find(".//fillUnits/fillUnit") for x in (cart, dispenser))
assert unit.get("fillTypes") == other.get("fillTypes") and unit.get("capacity") == other.get("capacity")
colors = lambda x: [(c.get("saveId"), c.get("color"), c.get("isDefault")) for c in x.findall("baseColorConfigurations/baseColorConfiguration")]
assert colors(cart) == colors(dispenser) and colors(cart)[0][0] == "GRAPHITE"
first = materials[mappings["body"].get("materialIds").split(",")[0]]
assert first.get("customShaderId") is not None, "slot 0 of the body is the paint (TETHERED_PAINT)"
assert sum(m.get("customShaderId") is not None for m in materials.values()) == 1
tools = (ROOT / "scripts/items/ADS_HandTools.lua").read_text(encoding="utf-8")
assert re.search(r'drumTrolley\.xml"\):gsub\([^\n]*\n\s*body = "body", bodyMaterial = 0', tools)
code = (ROOT / "scripts/items/ADS_OilDispenser.lua").read_text(encoding="utf-8")
assert 'spec.hoseNode == nil' in code and 'findChild(spec.barrelNode, "hose")' in code


# Poses: the scene is parked, the end of enterAnimation is the pushed pose.
def vec(value):
    return [float(v) for v in (value or "0 0 0").split()]


def turn(r, p):
    (a, b, c), (x, y, z) = map(math.radians, r), p
    y, z = y * math.cos(a) - z * math.sin(a), y * math.sin(a) + z * math.cos(a)
    x, z = x * math.cos(b) + z * math.sin(b), -x * math.sin(b) + z * math.cos(b)
    return x * math.cos(c) - y * math.sin(c), x * math.sin(c) + y * math.cos(c), z


parts = {p.get("node"): p for p in cart.findall("animations/animation[@name='enterAnimation']/part[@node]")}
assert cart.find("enterable/enterAnimation").get("name") == "enterAnimation"


def world(name, point=(0, 0, 0), pushed=False):
    node = mappings[name]
    while node is not root:
        part = parts.get(node.get("name")) if pushed else None
        t = vec(part.get("endTrans") if part is not None and part.get("endTrans") else node.get("translation"))
        r = vec(part.get("endRot") if part is not None and part.get("endRot") else node.get("rotation"))
        point = [a + b for a, b in zip(turn(r, point), t)]
        node = parents[node]
    return point


for name, part in parts.items():
    for key, attribute in (("startRot", "rotation"), ("startTrans", "translation")):
        if part.get(key):
            assert vec(part.get(key)) == vec(mappings[name].get(attribute)), name
near = lambda a, b, eps=0.002: all(abs(p - q) < eps for p, q in zip(a, b))
# In the pushed pose the visible caster stands on physics wheel 3; its steering axis is vertical.
assert near(world("casterWheel", pushed=True), world("wheelRear"))
assert near(world("casterSteer", (0, 1, 0), True), [a + b for a, b in zip(world("casterSteer", pushed=True), (0, 1, 0))])
assert world("casterWheel")[1] > 0.3, "the caster is up while parked"
srp = cart.find("speedRotatingParts/speedRotatingPart")
assert srp.get("wheelIndex") == "3" and srp.get("applySteeringAngle") == "true"
wheels = cart.findall(".//wheels/wheel/physics")
for wheel in wheels:
    node = wheel.get("driveNode") or wheel.get("repr")
    assert abs(world(node)[1] - float(wheel.get("radius"))) < 0.001, node
# Handle at hand height in front of the player, the drum upright when parked.
grip = world("playerLeftHandTarget", pushed=True)
assert 0.8 < grip[1] < 1.05 and 0.2 < grip[2] - vec(mappings["player"].get("translation"))[2] < 0.45, grip
assert near(world("barrel", (0, 1, 0)), [a + b for a, b in zip(world("barrel"), (0, 1, 0))])
assert 0.0 < world("barrel", (0, 0.150, 0))[1] < 0.01, "drum base just above the floor"
# The support polygon of the physics wheels holds the center of mass.
com = vec(cart.find("base/components/component").get("centerOfMass"))
shift = cart.find("animations/animation[@name='enterAnimation']/part[@componentIndex='1']")
pushed_com = vec(shift.get("endCenterOfMass"))
assert vec(shift.get("startCenterOfMass")) == com, "the animation starts from the parked center of mass"
rear, front = world("wheelRear")[2], world("wheelFrontLeft")[2]
assert all(rear < c[2] < front for c in (com, pushed_com))


# Players reported it tipping forward. Speed (m/s) whose energy lifts the center of mass over the
# front wheels when they stop dead: not lower than on the oil dispenser trolley.
def tip_speed(center, front_z):
    return math.sqrt(2 * 9.81 * (math.hypot(front_z - center[2], center[1]) - center[1]))


other_com = vec(dispenser.find("base/components/component").get("centerOfMass"))
other_i3d = ET.parse(ROOT / dispenser.findtext("base/filename")).getroot()
other_front = vec(other_i3d.find(".//Shape[@name='wheelFrontLeft']").get("translation"))[2]
assert tip_speed(pushed_com, front) >= tip_speed(other_com, other_front)

# Colliders: compound children in the body's groups; the player's leaves first on stepping out.
colliders = [s for s in root.iter("Shape") if s.get("compoundChild") == "true"]
assert len(colliders) == 9 and all(s.get("collisionFilterMask") == root.get("collisionFilterMask")
                                   and s.get("nonRenderable") == "true" for s in colliders)
end = max(float(p.get("endTime")) for p in parts.values())
assert all(float(parts[n].get("startTime")) > 0.95 * end for n in ("playerCollision01", "playerCollision02"))
for name in [n.get("node") for n in cart.findall("tensionBeltObject/meshNodes/meshNode")] + ["beltDrum"]:
    assert mappings[name].get("nonRenderable") == "true" and mappings[name].get("collision") == "false", name

# Shop entries and texts in every language.
items = [s.get("xmlFilename") for s in desc.findall("storeItems/storeItem") if "drumTrolley/" in s.get("xmlFilename")]
assert items == ["objects/drumTrolley/drumTrolley.xml", "objects/drumTrolley/drumTrolley_placeable.xml"]
placeable = ET.parse(ROOT / items[1]).getroot()
assert placeable.find("placeableVehicle/vehicle").get("xmlFilename") == items[0]
assert (ROOT / placeable.findtext("base/filename")).is_file()
assert placeable.findtext("storeData/price") == cart.findtext("storeData/price")
keys = set(re.findall(r"\$l10n_(ads_\w+)", text))
files = list((ROOT / "translations").glob("l10n_*.xml"))
assert len(files) == 16
for path in files:
    names = {e.get("name") for e in ET.parse(path).iter("text") if e.get("text")}
    assert not keys - names, (path.name, sorted(keys - names))
print("drum trolley wiring ok")

"""OD-65 tank and battery clearance and transport geometry in cart-local metres."""

from hashlib import sha256
from pathlib import Path
import xml.etree.ElementTree as ET


ROOT = Path(__file__).resolve().parents[1]
CONFIG = ROOT / "objects/oilDrainCart/oilDrainCart.xml"

# GIANTS Editor 10.0.13 inspected the shipped shapes with getShapeVertexPositions.
# Split the battery's 11,452 vertices at x = -0.243 m and include every
# intersection of a segment joining opposite sides of the plane. The two
# outward-rounded boxes therefore also cover triangles crossing the split.
# Refresh these measurements if a sidecar changes.
SHAPES_DIGESTS = {
    "oilDrainCart.i3d.shapes": "2d85a8c8491ad1e63be879b1635988616d617a3cd962bde3796571dbcb8af64d",
    "oilDrainCartTank.i3d.shapes": "b8587ac820b3e306af592e239727d62df72cd7a08fdca1a1fce579ea0ef05b32",
    "oilDrainCartBattery.i3d.shapes": "d216bb06b3a3ae7cf757ec486a0c03cee42278e545a698addbe860a4a70ef328",
    "oilDrainCartBeltHulls.i3d.shapes": "ee53109bbd5a690938d1232fb26243742d8da2d5a6c97f95e6802e475dc10e36",
    "oilDrainCartHandleBeltHulls.i3d.shapes": "59bd5f570b0d25d880602f1e270d8491e8cf0b2f6f03549267c5f17c93e50560",
}
# Outward-rounded bounds of the 3,354 exported tank vertices, including mounting tabs.
TANK = ((-0.304001, 0.038250, -0.608001), (0.304001, 0.087961, 0.468001))
BATTERY_RIGHT = ((-0.269289, 0.136538, -0.900464), (-0.243000, 0.255452, -0.694500))
BATTERY_INBOARD = ((-0.243000, 0.105800, -0.900464), (0.054075, 0.334061, -0.694500))
PUMP_BELT = ((-0.333999, 0.075001, -0.966000), (0.333999, 0.370999, -0.600001))
PUMP_COLLISION_REAR = -0.129999
BATTERY_SHAPES = ("Kit", "Segment1", "Segment2", "Segment3", "Segment4", "Charging", "Full")
BODY_HULLS = ("beltTray", "beltRearAxle", "beltPump", "beltCasterLeft", "beltCasterRight")
HANDLE_HULLS = (
    "beltHandlePostLeft", "beltHandlePostRight", "beltHandleShoulderLeft",
    "beltHandleShoulderRight", "beltHandleGrip", "beltHandleHose", "beltCord",
)
RIGID_BODY_FLAGS = ("dynamic", "static", "kinematic", "compound", "compoundChild", "trigger")


def load_asset(path):
    asset = ET.parse(path)
    sidecar = asset.find("Shapes").get("externalShapesFile")
    assert sha256(path.with_name(sidecar).read_bytes()).hexdigest() == SHAPES_DIGESTS[sidecar], (
        f"{sidecar} changed. Measure the shipped geometry again in GIANTS Editor."
    )
    return asset


def reference_path(asset, name):
    reference = asset.find(f".//ReferenceNode[@name='{name}']")
    assert reference.get("referenceRuntimeLoaded") == "true", name
    return asset.find(f"Files/File[@fileId='{reference.get('referenceId')}']").get("filename")


def vector(node, attribute, default):
    return tuple(map(float, node.get(attribute, default).split()))


def child(parent, name):
    matches = [node for node in parent if node.get("name") == name]
    assert len(matches) == 1, name
    return matches[0]


def translation(nodes):
    offsets = []
    for node in nodes:
        assert vector(node, "rotation", "0 0 0") == (0, 0, 0), node.get("name")
        assert vector(node, "scale", "1 1 1") == (1, 1, 1), node.get("name")
        offsets.append(vector(node, "translation", "0 0 0"))
    return tuple(map(sum, zip(*offsets)))


def shifted(box, offset):
    return tuple(tuple(value + delta for value, delta in zip(corner, offset)) for corner in box)


def probe_box(probe, *ancestors):
    assert probe.tag == "TransformGroup" and vector(probe, "rotation", "0 0 0") == (0, 0, 0)
    x, y, z = vector(probe, "scale", "1 1 1")
    position = tuple(a + b for a, b in zip(vector(probe, "translation", "0 0 0"), translation(ancestors)))
    return shifted(((-x, -y, -z), (x, y, z)), position)


def contains(outer, inner):
    return all(low <= start <= end <= high for low, start, end, high in zip(outer[0], inner[0], inner[1], outer[1]))


vehicle = ET.parse(CONFIG)
model_path = ROOT / vehicle.findtext("base/filename")
model = load_asset(model_path)
cart = model.find("Scene")[0]
assert cart.get("dynamic") == cart.get("compound") == "true"

battery_group = child(cart, "odBattery")
battery_ref = child(battery_group, "odBatteryAsset")
battery_model = load_asset(model_path.with_name(reference_path(model, "odBatteryAsset"))).find("Scene")[0]
assert [shape.get("name") for shape in battery_model] == ["odBattery" + suffix for suffix in BATTERY_SHAPES]
assert [shape.get("shapeId") for shape in battery_model] == [str(i) for i in range(1, len(BATTERY_SHAPES) + 1)]
for node in battery_group.iter():
    assert all(node.get(flag) != "true" for flag in RIGID_BODY_FLAGS), node.get("name")
for shape in battery_model:
    assert shape.tag == "Shape" and len(shape) == 0
    assert all(shape.get(flag) != "true" for flag in RIGID_BODY_FLAGS), shape.get("name")
    assert translation((shape,)) == (0, 0, 0), shape.get("name")

position = translation((battery_group, battery_ref, battery_model))
outboard = shifted(BATTERY_RIGHT, position)
inboard = shifted(BATTERY_INBOARD, position)
body_clearance = child(cart, "bodyClearance")
pump_probe = probe_box(child(body_clearance, "pumpProbe"), body_clearance)
battery_probe = probe_box(child(battery_group, "odBatteryProbe"), battery_group)
assert contains(pump_probe, inboard), "Battery assembly escapes the pump clearance box"
assert contains(battery_probe, outboard), "Outboard battery wiring or tray escapes the battery clearance box"
assert battery_probe[0][0] < pump_probe[0][0] < battery_probe[1][0] < 0
assert pump_probe[0][2] <= battery_probe[0][2] < battery_probe[1][2] <= pump_probe[1][2]

pump_collision = child(cart, "pumpCollision")
assert pump_collision.get("shapeId") == "3" and pump_collision.get("compoundChild") == "true"
assert pump_collision.get("collision") != "false"
pump_collision_rear = translation((pump_collision,))[2] + PUMP_COLLISION_REAR
assert pump_collision_rear < min(outboard[0][2], inboard[0][2]), "Battery extends aft of the pump collider"

mappings = {node.get("id"): node.get("node") for node in vehicle.findall("i3dMappings/i3dMapping")}

tank = child(cart, "odTank")
assert tank.get("visibility") == "false" and mappings["odTank"] == f"0>{list(cart).index(tank)}"
ref = child(tank, "odTankAsset")
asset = load_asset(model_path.with_name(reference_path(model, "odTankAsset")))
assembly = asset.find("Scene")[0]
shell = child(assembly, "odTankKit")
assert mappings["odTankKit"] == f"{mappings['odTank']}|{list(tank).index(ref)}|{list(assembly).index(shell)}"
paint = shell.get("materialIds").split(",")[0]
assert asset.find(f"Materials/Material[@materialId='{paint}']/CustomParameter[@name='colorScale']") is not None
tray = probe_box(child(body_clearance, "trayProbe"), body_clearance)
assert contains(tray, shifted(TANK, translation((tank, ref, assembly, shell)))), "Tank escapes slide clearance"

# GE confirmed all registered hulls are CPU meshes with UV0, without physics.
# Verify the mapping through the referenced I3Ds and keep the pump hull on the fixed body.
belt_nodes = vehicle.findall("tensionBeltObject/meshNodes/meshNode")
assert tuple(node.get("node") for node in belt_nodes) == BODY_HULLS + HANDLE_HULLS
fold = child(cart, "foldHandle")
for parent, ref_name, names, shape_ids in (
    (cart, "oilDrainCartBeltHulls", BODY_HULLS, (1, 2, 3, 4, 5)),
    (fold, "oilDrainCartHandleBeltHulls", HANDLE_HULLS, (1, 2, 3, 4, 5, 6, 19)),
):
    ref = child(parent, ref_name)
    ref_root = load_asset(model_path.with_name(reference_path(model, ref_name))).find("Scene")[0]
    hull_group = child(ref_root, "beltHulls")
    root_path = "0>" if parent == cart else f"0>{list(cart).index(parent)}|"
    group_path = f"{root_path}{list(parent).index(ref)}|{list(ref_root).index(hull_group)}"
    for name, shape_id in zip(names, shape_ids):
        hull = child(hull_group, name)
        assert mappings[name] == f"{group_path}|{list(hull_group).index(hull)}", name
        assert hull.get("shapeId") == str(shape_id), name
        assert hull.tag == "Shape" and hull.get("nonRenderable") == "true" and hull.get("collision") == "false", name
        assert all(hull.get(flag) != "true" for flag in RIGID_BODY_FLAGS), name
    if parent == cart:
        pump_hull = child(hull_group, "beltPump")
        pump_belt_bounds = shifted(PUMP_BELT, translation((ref, ref_root, hull_group, pump_hull)))
        assert contains(pump_belt_bounds, outboard) and contains(pump_belt_bounds, inboard), (
            "The battery no longer fits under the standard pump tension-belt hull"
        )

print("OD-65 tank and battery fit the slide probes, battery fits the stock transport belt hull")

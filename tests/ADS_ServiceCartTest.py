"""Service cart wiring: i3d mappings, storage points, drawer, display zones,
paint, physics, type and text registration."""
from pathlib import Path
import re
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
CART_XML = ROOT / "objects/serviceCart/serviceCart.xml"
cart = ET.parse(CART_XML).getroot()
i3d = ET.parse(ROOT / cart.findtext("base/filename")).getroot()
assert (ROOT / "objects/serviceCart/serviceCart.i3d.shapes").is_file()
assert (ROOT / cart.findtext("storeData/image")).is_file()
# The only service cart: no other cart files or store items.
assert sorted(p.name for p in (ROOT / "objects/serviceCart").iterdir()) == [
    "serviceCart.i3d", "serviceCart.i3d.shapes", "serviceCart.xml"]


def resolve(path):
    component, _, rest = path.partition(">")
    nodes = [c for c in i3d.find("Scene") if c.tag in ("Shape", "TransformGroup")]
    node = nodes[int(component)]
    for index in filter(None, rest.split("|")):
        kids = [c for c in node if c.tag in ("Shape", "TransformGroup", "Camera", "Light")]
        node = kids[int(index)]
    return node


def vector(node, key):
    return [float(v) for v in (node.get(key) or "0 0 0").split()]


# Every mapping points at the node of the same name.
mappings = {}
for mapping in cart.findall("i3dMappings/i3dMapping"):
    node = resolve(mapping.get("node"))
    assert node.get("name") == mapping.get("id"), (mapping.get("id"), node.get("name"))
    mappings[mapping.get("id")] = node

# Only permanent outlines are registered unconditionally. Stored items
# are selected by ADS_FieldServiceSkid.getMeshNodes from the current slots.
fixed = {"beltFrame", "beltRack", "beltHook", "beltHandle", "beltDrawer", "beltDrawerPull",
         "beltFixedLeft", "beltFixedRight", "beltCasterLeft", "beltCasterRight"}
cargo = {"beltBatteryS", "beltBatteryM", "beltBatteryL", "beltGreaseGun", "beltJumperCables",
         "beltTop1", "beltTop2", "beltTop3", "beltTop4"}
registered = [n.get("node") for n in cart.findall("tensionBeltObject/meshNodes/meshNode")]
assert len(registered) == len(fixed) and set(registered) == fixed
for name in fixed | cargo:
    shape = mappings[name]
    assert shape.tag == "Shape" and shape.get("nonRenderable") == "true", name
    assert shape.get("collision") == "false" and shape.get("castsShadows") == "false", name
    assert not any(key in shape.attrib for key in ("dynamic", "kinematic", "compoundChild")), name
for name in ("beltDrawer", "beltDrawerPull"):
    assert mappings[name] in list(mappings["cartDrawer"])
for side in ("Left", "Right"):
    assert mappings["beltCaster" + side] in list(mappings["casterSteer" + side])

# Every node the XML or the scripts name is mapped.
text = CART_XML.read_text(encoding="utf-8")
used = set(re.findall(r'(?:node|repr|driveNode|node1|node2|playerNode|targetNode|rotateNode)="([A-Za-z]\w*)"', text))
skid_lua = (ROOT / "scripts/items/ADS_FieldServiceSkid.lua").read_text(encoding="utf-8")
case_lua = (ROOT / "scripts/items/ADS_ToolCase.lua").read_text(encoding="utf-8")
used |= set(re.findall(r'"(cartDisplay\w+)"', skid_lua))
used |= {"cartDrawer", "cartDrawerHandle", "cartDrawerSlide", "cartJumperCables", "cartFramePaint", "cartDrawerPaint",
         "cartDrawerInterior", "cartDrawerInteriorPaint"}
used |= set(re.findall(r'node = "(\w+Node)"', case_lua))
missing = sorted(name for name in used if name not in mappings)
assert not missing, missing

# Storage only: no tanks, guns or skid nodes; two compartments, the drawer
# (tools, from the drawer front: local -Z turned to i3d +X) and the cart storage.
assert cart.find("fillUnit") is None and cart.find("handToolHolders") is None
assert not [m for m in mappings if m.startswith("skid")]
lockers = sorted(m for m in mappings if m.endswith("Locker"))
assert lockers == ["cartDrawerLocker", "cartStorageLocker"], lockers
assert vector(mappings["cartDrawerLocker"], "rotation")[1] == -90 and vector(mappings["cartDrawerLocker"], "translation")[1] > 0.7
assert 0.3 < vector(mappings["cartStorageLocker"], "translation")[1] < 0.7

# Drawer: the pull and the front paint move with it; the pockets and the
# interior paint sit in its interior group, hidden while it is shut. It sits
# in the cabinet under the worktop, the drawer front at i3d +X.
drawer = mappings["cartDrawer"]
interior = mappings["cartDrawerInterior"]
for name in ("cartDrawerHandle", "cartDrawerPaint", "cartDrawerInterior"):
    assert mappings[name] in list(drawer), name
for name in ("wrenchNode", "ratchetNode", "filterPliersNode", "batteryTesterNode", "cartDrawerInteriorPaint"):
    assert mappings[name] in list(interior), name
assert all(abs(v) < 1e-4 for v in vector(interior, "translation") + vector(interior, "rotation"))

# Levels of detail: the heavy meshes are lodDistance groups of three meshes
# under their mapped name; the drawer interior and rails only draw up close.
for name in ("cartVisual", "cartDriverSet", "cartJumperCables"):
    group = next(e for e in i3d.iter("TransformGroup") if e.get("name") == name)
    assert len(group.get("lodDistance").split()) == 3, name
    assert [c.get("name") for c in group] == [name + "LOD%d" % i for i in range(3)], name
for name in ("cartDrawerInterior", "cartDrawerSlide"):
    group = next(e for e in i3d.iter("TransformGroup") if e.get("name") == name)
    assert all(float(e.get("clipDistance")) <= 30 for e in group.iter("Shape")), name
assert 0.75 < vector(drawer, "translation")[1] < 0.85

# Display zones: the lower and middle shelves and the worktop, the battery at
# the handle end (i3d -Z), unrotated so an item's long side lies across the cart;
# the grease gun at the nose end, turned so its length (its Z) lies across too.
zones = {m: vector(mappings[m], "translation") for m in mappings if m.startswith("cartDisplay")}
assert sorted(zones) == sorted(["cartDisplayBattery", "cartDisplayGreaseGun"] + [f"cartDisplayLower{i}" for i in (1, 2)]
                               + [f"cartDisplayMiddle{i}" for i in (1, 2, 3, 4)] + [f"cartDisplayTop{i}" for i in (1, 2, 3, 4)])
assert all(mappings[m].get("rotation") is None for m in zones if m != "cartDisplayGreaseGun")
assert vector(mappings["cartDisplayGreaseGun"], "rotation") == [0.0, 90.0, 0.0]
assert zones["cartDisplayGreaseGun"][1] > 0.85
assert zones["cartDisplayGreaseGun"][2] > max(z[2] for m, z in zones.items() if "Top" in m), "nose end"
assert all(z[1] < 0.2 for m, z in zones.items() if "Lower" in m)
assert all(0.45 < z[1] < 0.6 for m, z in zones.items() if "Middle" in m)
assert all(z[1] > 0.85 for m, z in zones.items() if "Top" in m or "Battery" in m)
assert zones["cartDisplayBattery"][2] < min(z[2] for m, z in zones.items() if "Top" in m)
middle = sorted(z[2] for m, z in zones.items() if "Middle" in m)
assert all(abs((b - a) - 0.19) < 0.001 for a, b in zip(middle, middle[1:])), middle

# Paint: one vehicleShader material on the frame and the drawer, both bound
# to the base color slot.
painted = [m for m in i3d.find("Materials") if m.get("name") == "ADS | Paintable panels"]
assert len(painted) == 1 and painted[0].get("customShaderId") is not None
assert not any(m.get("emissiveColor") for m in i3d.find("Materials"))
for node in ("cartFramePaint", "cartDrawerPaint", "cartDrawerInteriorPaint"):
    assert set(mappings[node].get("materialIds").split(",")) == {painted[0].get("materialId")}, node
assert cart.find("baseColorConfigurations/material").get("materialSlotName") == "adsServiceCartPaint"
assert cart.find("designColorConfigurations") is None
assert skid_lua.count('slot = "adsServiceCartPaint"') == 3
assert all(c.get("color").startswith("ADS_EQUIPMENT_")
           for c in cart.findall("baseColorConfigurations/baseColorConfiguration"))

# Contents: empty or with the field service case tools, as on the case.
case = ET.parse(ROOT / "objects/toolBox/toolBox.xml").getroot()
contents = lambda x: [(c.get("saveId"), c.get("price")) for c in x.findall("design2Configurations/design2Configuration")]
assert contents(cart) == contents(case) == [("EMPTY", "0"), ("WITH_TOOLS", "240")]

# Type, store item and texts.
desc = ET.parse(ROOT / "modDesc.xml").getroot()
carts = [s.get("xmlFilename") for s in desc.findall("storeItems/storeItem") if "serviceCart/" in s.get("xmlFilename")]
assert carts == ["objects/serviceCart/serviceCart.xml"], carts
types = {t.get("name"): t for t in desc.findall("vehicleTypes/type")}
specs = [s.get("name") for s in types[cart.get("type")].findall("specialization")]
assert specs == ["pushHandTool", "adsPushCart", "adsFieldServiceSkid"], specs
assert "pushable" in cart.get("type").lower(), "keeps the ADS damage specialization off the cart"
keys = set(re.findall(r"\$l10n_(ads_\w+)", text))
skid_keys = set(re.findall(r'"(ads_service_cart_\w+)"', skid_lua))
for path in (ROOT / "translations").glob("l10n_*.xml"):
    names = {e.get("name") for e in ET.parse(path).iter("text") if e.get("text")}
    assert not (keys | skid_keys) - names, (path.name, sorted((keys | skid_keys) - names))
    assert not [n for n in names if n.startswith(("ads_small_service_cart", "ads_fluid_service_cart"))], path.name

# Physics: a dynamic compound root whose collision shapes are compound children,
# so the cart collides, carries its wheels and blocks the shop spot.
body = i3d.find("Scene/Shape")
assert body.get("dynamic") == "true" and body.get("compound") == "true" and body.get("nonRenderable") == "true"
collisions = [s for s in body.findall("Shape") if s.get("name").endswith("Collision")]
assert sorted(s.get("name") for s in collisions) == sorted(
    ["handleCollision", "hookCollision", "rackCollision", "displayBatterySCollision", "displayBatteryMCollision",
     "displayBatteryLCollision", "displayGreaseGunCollision"] + ["displayTop%dCollision" % i for i in range(1, 5)])
assert all(s.get("compoundChild") == "true" and s.get("nonRenderable") == "true"
           and s.get("collisionFilterGroup") == body.get("collisionFilterGroup") for s in collisions)

# The rolling sound named by the cart is registered, and the inventory knows the type.
audio = (ROOT / "scripts/core/ADS_Audio.lua").read_text(encoding="utf-8")
assert f'id = "{cart.find("adsPushCart").get("soundId")}"' in audio
inventory = (ROOT / "scripts/core/ADS_Inventory.lua").read_text(encoding="utf-8")
assert f"{cart.get('type')} = true" in inventory and "servicecart =" in inventory
print("service cart wiring ok")

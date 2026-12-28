"""Verify the shop variants, I3D grip and stock nodes used by chain service items."""

from pathlib import Path
import re
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
DIR = ROOT / "objects/chainService"
descriptor = ET.parse(ROOT / "modDesc.xml")
registered = [n.get("xmlFilename") for n in descriptor.findall("storeItems/storeItem")]
keys = {"ads_chain_oil_box_bottles", "ads_filltype_chain_oil", "ads_unit_ml_short",
        "ads_oiler_no_bottle_access", "ads_oiler_no_oiler_access"}


def load(name):
    path = DIR / (name + ".xml")
    assert registered.count(path.relative_to(ROOT).as_posix()) == 1, name
    keys.update(re.findall(r"\$l10n_(ads_\w+)", path.read_text(encoding="utf-8")))
    item = ET.parse(path)
    assert (ROOT / item.findtext("storeData/image")).read_bytes()[:4] == b"DDS "
    return item


def mapped_nodes(item):
    model = ROOT / item.findtext("base/filename")
    tree = ET.parse(model)
    for ref in tree.findall("Files/File"):
        assert (model.parent / ref.get("filename")).is_file(), ref.attrib
    nodes = {}
    for mapping in item.findall("i3dMappings/i3dMapping"):
        root, children = mapping.get("node").split(">")
        node = tree.find("Scene")[int(root)]
        if children:
            for index in children.split("|"):
                node = node[int(index)]
        nodes[mapping.get("id")] = node
    return nodes


shop = load("buy_chainOil")
options = shop.findall("multipleItemPurchaseAmountConfigurations/multipleItemPurchaseAmountConfiguration")
files = shop.findall("adsGreasePurchase/item")
assert [int(option.get("name")) for option in options] == [1, 5, 10] and len(files) == 3
assert len(shop.findall("multipleItemPurchase/itemPositions/itemPosition")) == 1
for i, (name, count) in enumerate((("chainOil", 1), ("chainOilBox5", 5), ("chainOilBox10", 10), ("leverOiler", 0))):
    item = load(name)
    vehicle_type = item.getroot().get("type")
    registered_type = descriptor.find(f"vehicleTypes/type[@name='{vehicle_type}']")
    assert registered_type is not None and registered_type.get("parent") == "pallet"
    assert registered_type.find("specialization[@name='adsServiceMaterial']") is not None
    if count > 1:
        assert registered_type.find("specialization[@name='adsGreaseBox']") is not None
    if count:
        assert ROOT / files[i].get("filename") == DIR / (name + ".xml")
        assert int(shop.findtext("storeData/price")) + int(options[i].get("price")) == int(item.findtext("storeData/price"))
    unit = item.find(".//fillUnits/fillUnit")
    assert unit.get("fillTypes") == "ADS_CHAIN_OIL" and unit.get("unitTextOverride") == "$l10n_ads_unit_ml_short"
    assert int(unit.get("capacity")) == (count * 500 or 300)
    assert int(unit.get("startFillLevel")) == count * 500
    assert item.findtext("base/supportsPickUp") == "true"
    nodes = mapped_nodes(item)
    assert nodes["visual"].get("name") == "visual"
    assert nodes["dynamicMountTrigger"].get("trigger") == "true"
    assert nodes["beltHull"].tag == "ReferenceNode"
    for suffix in (".i3d.shapes", "BeltHull.i3d.shapes"):
        assert (DIR / (name + suffix)).stat().st_size > 0
    if count > 1:
        slots = nodes[item.find("adsGreaseBox").get("bottleNode")]
        assert len(slots) == count and len({slot.get("shapeId") for slot in slots}) == 1
        assert len({slot.get("translation") for slot in slots}) == count
    else:
        hand = load(name + "Hand")
        assert hand.getroot().get("type") == "adsGreaseGunHand"
        hand_nodes = mapped_nodes(hand)
        if name == "leverOiler":
            assert hand_nodes["firstPersonNode"].get("name") == "firstPersonNode"
            head = nodes["visual"].find("TransformGroup[@name='pumpHead']")
            assert {"lever", "plunger", "oilOutlet"} <= {node.get("name") for node in head}
            assert nodes["visual"].find("TransformGroup[@name='oilFill']") is not None
        else:
            assert hand_nodes["firstPersonNode"].get("name") == "bottleFirstPerson"
            assert nodes["visual"].find("Shape[@name='cap']") is not None
            assert nodes["visual"].find("TransformGroup[@name='pourOrigin']") is not None
        grip = hand_nodes["carryGrip"]
        assert grip.get("name") == "carryGrip"
        assert nodes["visual"].find("TransformGroup[@name='carryGrip']") is not None

for name in ("oilChain", "oilerRefill"):
    assert (ROOT / "images/icons/service/consumables" / f"{name}.dds").read_bytes()[:4] == b"DDS "

for path in (ROOT / "translations").glob("l10n_*.xml"):
    entries = [node.get("name") for node in ET.parse(path).findall("texts/text") if node.get("text")]
    for key in keys:
        assert entries.count(key) == 1, (path, key)

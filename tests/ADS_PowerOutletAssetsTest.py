"""Verify construction entries and the exported lid/plug/cable hierarchy together."""

from pathlib import Path
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
desc = ET.parse(ROOT / "modDesc.xml")
registered = [n.get("xmlFilename") for n in desc.findall("storeItems/storeItem")]
kind = desc.find("placeableTypes/type[@name='adsPowerOutlet']")
assert kind.get("parent") == "placeable"
assert [node.get("name") for node in kind] == ["placement", "adsPowerOutlet"]
spec = desc.find("placeableSpecializations/specialization[@name='adsPowerOutlet']")
assert (ROOT / spec.get("filename")).is_file()
keys = {"ads_powerOutlet_wallPlacementRequired", "ads_outlet_take", "ads_outlet_return",
        "ads_outlet_connect", "ads_outlet_disconnect", "ads_outlet_no_heater"}


def resolve(scene, index):
    root, children = index.split(">")
    node = scene[int(root)]
    for child in children.split("|"):
        node = node[int(child)]
    return node


sounds = ET.parse(ROOT / "sounds/ads_sounds.xml")
click = sounds.find("powerOutletConnect")
assert click.get("file") == sounds.find("fieldServiceSkidSwitchOn").get("file")
for sound in (click, sounds.find("toolCaseTake2D")):
    assert (ROOT / sound.get("file")).read_bytes()[:4] == b"OggS"

for model in ("wallOutlet", "powerPost"):
    path = f"objects/powerOutlets/{model}.xml"
    assert registered.count(path) == 1
    item = ET.parse(ROOT / path).getroot()
    assert item.get("type") == "adsPowerOutlet"
    store = item.find("storeData")
    assert store.findtext("species") == "PLACEABLE"
    assert store.findtext("showInStore", "true") == "true"
    assert store.findtext("brush/category") == "buildings" and store.findtext("brush/tab") == "tools"
    assert (ROOT / store.findtext("image")).read_bytes()[:4] == b"DDS "
    for field in ("name", "functions/function"):
        keys.add(store.findtext(field).removeprefix("$l10n_"))
    filename = ROOT / item.findtext("base/filename")
    i3d = ET.parse(filename)
    assert (filename.parent / i3d.find("Shapes").get("externalShapesFile")).is_file()
    for file in i3d.findall("Files/File"):
        assert (filename.parent / file.get("filename")).is_file()
    scene = i3d.find("Scene")
    nodes = {entry.get("id"): resolve(scene, entry.get("node")) for entry in item.find("i3dMappings")}
    outlet = item.find("powerOutlet")
    assert (outlet.get("wallMounted") == "true") == (model == "wallOutlet")
    mount, lid, plug, start, end, tail = (nodes[outlet.get(name)] for name in
        ("plugMount", "lid", "plug", "cableAttach", "endPlug", "endCableAttach"))
    assert lid.get("name") == "outletLid" and lid.find("Shape[@name='cover']") is not None
    assert plug in mount and start in plug and tail in end and plug is not end
    assert nodes[click.get("linkNode")] is end
    assert start.get("name") == tail.get("name") == "cableAttach"
    assert plug.get("visibility") == end.get("visibility") == "false"
    face = plug.find("TransformGroup[@name='plugFace']")
    assert all(abs(float(a) + float(b)) < 1e-6 for a, b in
               zip(plug.get("translation").split(), face.get("translation").split()))
    assert any(node.get("static") == "true" for node in scene.iter("Shape")), model
    for box in item.findall("placement/testAreas/testArea"):
        assert nodes[box.get("endNode")] in nodes[box.get("startNode")]

assert (ROOT / "images/icons/service/powerPlug.dds").read_bytes()[:4] == b"DDS "
locales = list((ROOT / "translations").glob("l10n_*.xml"))
assert len(locales) == 16
for filename in locales:
    texts = ET.parse(filename).find("texts")
    for key in keys:
        rows = texts.findall(f"text[@name='{key}']")
        assert len(rows) == 1 and rows[0].get("text"), (filename, key)

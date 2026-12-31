"""WO-8 store, holder and runtime node contracts for the installed and packed models."""
from pathlib import Path
import re
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
ASSETS = ROOT / "objects/wo8"
desc = ET.parse(ROOT / "modDesc.xml")
station = ET.parse(ASSETS / "wo8.xml")
package = ET.parse(ASSETS / "wo8_delivery.xml")
wand = ET.parse(ASSETS / "wo8Wand.xml")
registered = [n.get("xmlFilename") for n in desc.findall("storeItems/storeItem")]


def resolve(scene, path):
    top, rest = path.split(">")
    node = scene[int(top)]
    for index in rest.split("|"):
        node = node[int(index)]
    return node


def target(scene, path):
    return resolve(scene, path).get("name")


for name in ("wo8", "wo8_delivery", "wo8Wand"):
    assert registered.count(f"objects/wo8/{name}.xml") == 1
assert station.getroot().tag == "placeable"
assert station.findtext("storeData/species") == "PLACEABLE"
assert station.findtext("storeData/showInStore") == "true"
assert station.findtext("storeData/category") == "generators"
assert [station.findtext(f"storeData/brush/{field}") for field in ("type", "category", "tab")] == [
    "placeable", "production", "generators"]
assert package.findtext("storeData/category") == "adsVehicleMaintenance"
assert package.find("storeData/brush") is None
for product in (station, package, wand):
    assert (ROOT / product.findtext("storeData/image")).is_file()
    model = ROOT / product.findtext("base/filename")
    scene = ET.parse(model).find("Scene")
    for mapping in product.findall("i3dMappings/i3dMapping"):
        assert target(scene, mapping.get("node"))
for name in ("wo8", "wo8_delivery", "wo8_ghost"):
    model = ASSETS / (name + ".i3d")
    assert model.with_suffix(".i3d.shapes").stat().st_size > 0
    for file in ET.parse(model).findall("Files/File"):
        path = file.get("filename")
        assert path.startswith("$") or (ASSETS / path).is_file(), path

assert station.findtext("storeData/price") == package.findtext("storeData/price")
assert package.findtext("base/supportsPickUp") == "false"
assert [n.attrib for n in station.findall("colorConfigurations/colorConfiguration")] == [
    n.attrib for n in package.findall("baseColorConfigurations/baseColorConfiguration")]
holder = station.find("handToolHolders/handToolHolder")
assert holder.find("holder").get("type") == wand.find("storable/holderType").get("type")
tool = ET.parse(ROOT / "xml/handTools.xml").find(".//type[@name='adsWasteOilGeneratorWand']")
assert holder.findtext("spawnedHandToolFilename") == tool.get("xmlFile") == "objects/wo8/wo8Wand.xml"
assert wand.findtext("storeData/showInStore") == "false"
station_type = station.getroot().get("type")
kind = desc.find(f"placeableTypes/type[@name='{station_type}']")
specialization = desc.find(f"placeableSpecializations/specialization[@name='{station_type}']")
assert (ROOT / specialization.get("filename")).is_file()
specializations = [n.get("name") for n in kind.findall("specialization")]
assert len(specializations) == len(set(specializations))
assert {"placement", "leveling", "clearAreas", "handToolHolders", station_type}.issubset(specializations)
scene = ET.parse(ASSETS / "wo8.i3d").find("Scene")
area = station.find("placement/testAreas/testArea")
start = resolve(scene, area.get("startNode"))
end = resolve(scene, area.get("endNode"))
# GIANTS drops the entire placement test if the end isn't a direct child.
assert end in list(start) and end.get("name") == "areaEnd"
assert [float(v) for v in end.get("translation").split()] == [2.26, 1.96, 1.28]
assert station.find("leveling").get("requireLeveling") == "true"
for path in ("leveling/levelAreas/levelArea", "clearAreas/clearArea"):
    footprint = station.find(path)
    assert resolve(scene, footprint.get("startNode")) is start
    assert target(scene, footprint.get("widthNode")) == "areaWidth"
    assert target(scene, footprint.get("heightNode")) == "areaHeight"
nodes = station.find("wasteOilGenerator").attrib
assert holder.find("holder").get("node") == nodes["wandNode"]
assert {key: target(scene, value) for key, value in nodes.items()} == {
    "visualNode": "visual", "paintNode": "paintedBody", "switchNode": "starterSwitch", "hatchNode": "fuelHatch",
    "flapNode": "exhaustFlap", "fanNode": "radiatorFan", "display": "display", "wandNode": "stowedWand",
    "fillingNode": "fillPort", "hoseNode": "hoseOutlet", "exhaustNode": "exhaustOutlet",
    "lampNode": "statusLamp", "fillCapNode": "fillCap", "mountNode": "mountPoint"}
packed = ET.parse(ASSETS / "wo8_delivery.i3d")
assert target(packed.find("Scene"), package.find("wasteOilDelivery").get("paintNode")) == "paintedBody"
slot = package.find("baseColorConfigurations/material").get("materialSlotName")
for model in (packed, ET.parse(ASSETS / "wo8.i3d")):
    material = model.find(f"Materials/Material[@name='{slot}']")
    assert model.find(".//Shape[@name='paintedBody']").get("materialIds") == material.get("materialId")
shader = ET.parse(ASSETS / "wo8LcdShader.xml")
assert {p.get("name") for p in shader.findall("Parameters/Parameter")} >= {
    "lcdState", "oilDigits", "rateDigits", "genDigits", "gridDigits", "loadDigits", "sumDigits"}

translations = list((ROOT / "translations").glob("l10n_*.xml"))
assert len(translations) == 16
keys = {"ads_tutorial_wo8_title", "ads_tutorial_wo8_message"}
for asset in ASSETS.glob("*.xml"):
    keys.update(re.findall(r"\$l10n_(ads_wo8_\w+)", asset.read_text(encoding="utf-8")))
for folder in ("scripts", "gui"):
    for source in (ROOT / folder).rglob("*.lua"):
        keys.update(re.findall(r'"(ads_(?:inv_)?wo8_\w+)"', source.read_text(encoding="utf-8-sig")))
for path in translations:
    entries = [n for n in ET.parse(path).iter("text") if "wo8" in n.get("name", "")]
    strings = {n.get("name"): n.get("text") for n in entries}
    assert len(entries) == len(strings) and all(strings.values()), path
    assert strings["ads_inv_wo8_reading"].count("%s") == 4, path
    assert strings["ads_wo8_sell_oil"].count("%s") == 1, path
    assert set(strings) == keys, (path, set(strings) ^ keys)

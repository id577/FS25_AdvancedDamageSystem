"""Room heaters and thermometers offer the standard colors on real paint slots."""

from pathlib import Path
import xml.etree.ElementTree as ET


ROOT = Path(__file__).resolve().parents[1]
SHADER = ROOT / "objects" / "adsPaintMaskShader.xml"


def read_colors(root, kind):
    return [(c.get("name"), c.get("color"), c.get("saveId"), c.get("isDefault"))
            for c in root.findall(f"{kind}Configurations/{kind}Configuration")]


def check_slot(xml, slot):
    path = ROOT / xml.findtext("base/filename")
    asset = ET.parse(path)
    materials = asset.findall(f"Materials/Material[@name='{slot}']")
    assert len(materials) == 1, (path, slot)
    material = materials[0]
    ids = [entry.get("fileId") for entry in asset.findall("Files/File")]
    assert len(ids) == len(set(ids)), path
    files = {entry.get("fileId"): (path.parent / entry.get("filename")).resolve()
             for entry in asset.findall("Files/File")}
    assert files[material.get("customShaderId")] == SHADER, path
    mask = files[material.find("Custommap[@name='mPaintMask']").get("fileId")]
    header = mask.read_bytes()[:128]
    assert header[:4] == b"DDS " and header[84:88] == b"DXT5", mask
    used = {i for shape in asset.iter("Shape") for i in shape.get("materialIds", "").split(",")}
    assert material.get("materialId") in used, (path, slot)
    return list(map(float, material.find("CustomParameter[@name='colorScale']").get("value").split()))


reference = read_colors(ET.parse(ROOT / "objects/airCompressor/airCompressor.xml").getroot(), "baseColor")
assert len(reference) == 14
templates = {t.get("name") for t in ET.parse(ROOT / "modDesc.xml").iter() if t.get("name")}

heaters, meters = "objects/roomHeaters/", "objects/thermometers/"
products = [(heaters + m + ".xml",) for m in ("m03", "m15", "m60")]
products += [(heaters + m + "_delivery.xml", heaters + m + ".xml") for m in ("w03", "w15", "w60")]
products += [(meters + m + "Box.xml", meters + m + ".xml") for m in ("t10", "t20m")]
for product in products:
    palettes = []
    for filename in product:
        xml = ET.parse(ROOT / filename).getroot()
        placeable = xml.tag == "placeable"
        colors = read_colors(xml, "color" if placeable else "baseColor")
        # Only the default differs: it is the original paint of the model.
        assert [(c[0], c[2], c[3]) for c in colors] == [(c[0], c[2], c[3]) for c in reference], filename
        assert colors[1:] == reference[1:], filename
        assert all(c[1] in templates for c in colors[1:]), filename
        slot = (xml.find("wallMount").get("paintSlot") if placeable
                else xml.find("baseColorConfigurations/material").get("materialSlotName"))
        assert check_slot(xml, slot) == list(map(float, colors[0][1].split())), filename
        palettes.append(colors)
    assert all(palette == palettes[0] for palette in palettes), product

print("Room heaters and thermometers offer the standard colors")

"""SU-400 material coverage, paint configuration, printed legends and surface masks."""
from pathlib import Path
import struct
import xml.etree.ElementTree as ET

import numpy as np
from PIL import Image


folder = Path("objects/fieldServiceSkid")
vehicle = ET.parse(folder / "fieldServiceSkid.xml").getroot()
vehicle_type = ET.parse("modDesc.xml").find(f"vehicleTypes/type[@name='{vehicle.get('type')}']")
specs = [node.get("name") for node in vehicle_type.findall("specialization")]
assert specs.count("washable") == 1
assert "wearable" not in specs and vehicle.find("wearable").get("wearDuration") == "0"
assert vehicle.find("baseColorConfigurations/material").get("materialSlotName") == "adsServiceSkidPaint"

# Both racks share a palette, but WB-600 already uses designColor for its upper body.
palettes = []
for asset, group in (("fieldServiceSkid", "designColor"), ("superDutyWorkshop", "designColor2")):
    directory = Path("objects") / asset
    config = ET.parse(directory / f"{asset}.xml").find(group + "Configurations")
    slot = config.find("material")
    assert slot.get("materialSlotName") == "adsRoofRackPaint" and slot.get("materialTemplateUseColorOnly") == "true"
    palette = [(c.get("saveId"), c.get("color")) for c in config.findall(group + "Configuration")]
    assert len(palette) == len(dict(palette)) > 1 and palette[0][0] == "GRAPHITE"
    palettes.append(palette)
    model = ET.parse(directory / f"{asset}.i3d")
    paint = model.find("Materials/Material[@name='adsRoofRackPaint']")
    assert paint.find("CustomParameter[@name='colorScale']").get("value") == palette[0][1]
    rack = model.find(".//TransformGroup[@name='roofRack']")
    painted = set(model.findall(f".//Shape[@materialIds='{paint.get('materialId')}']"))
    assert painted <= set(rack.iter("Shape")) and len(rack) == 2
    for lod in rack:
        parts = set(lod.iter("Shape"))
        assert parts & painted and parts - painted, "paint and fixed trim must remain separate"
assert palettes[0] == palettes[1]

shader_path = Path("objects/superDutyWorkshop/textures/workshopWeatherShader.xml")
shader = ET.parse(shader_path)
variations = {v.get("name"): v.get("groups").split() for v in shader.findall("Variations/Variation")}
assert shader.find("Textures/Texture[@name='skidSurface']").get("defaultColorProfile") == "linearRGB"
assert "skid" not in variations["roadSpray"] and "skid" not in variations["sheltered"]

# Illuminated characters, switchable light inserts and the collision material are independent.
excluded = {"collision", "Charger | LCD characters", "Tank levels | pale green segments",
            "Work light | LED chips", "Work light | unlit LED chips",
            "Canopy lamps | frosted lens", "Canopy lamps | unlit frosted lens"}
response = {}
for suffix in ("", "Kit", "Crane"):
    scene = ET.parse(folder / f"fieldServiceSkid{suffix}.i3d")
    resources = {f.get("fileId"): folder / f.get("filename") for f in scene.findall("Files/File")}
    for mat in scene.findall("Materials/Material"):
        name = mat.get("name")
        mask = mat.find("Custommap[@name='skidSurface']")
        if name in excluded:
            assert mask is None, name
            continue
        assert mask is not None and resources[mask.get("fileId")] == folder / "skidSurface.dds", name
        assert resources[mat.get("customShaderId")].resolve() == shader_path.resolve()
        groups = variations[mat.get("customShaderVariation")]
        assert {"base", "skid"} <= set(groups)
        params = {p.get("name"): list(map(float, p.get("value").split())) for p in mat.findall("CustomParameter")}
        assert params["scratches_dirt_snow_wetness"] == [0] * 4
        if name == "ADS | Paintable panels":
            assert "skidPaint" in groups and len(params["colorScale"]) == 3
        if name == "ADS_handHoist":
            assert "chain" in groups and params["handChainTravel"] == [0] * 4
        response[name] = params["soilResponse"][0]
        assert 0 < response[name] <= 1 and len(params["wearResponse"]) == 2

assert "ADS_handHoist" in response and "ADS_mobileWorkshop" in response
assert response["Charger | smoked display lens"] < response["Side instruments | printed plates"] < response["ADS | Paintable panels"]
assert response["Tank levels | smoked window"] < response["SU-400 | tank and pump plates"] < response["Aluminium | tanks"]

# The two subsets of the printed mesh have different layouts. Swapping the
# slots still loads in the editor but maps unrelated text onto the instruments.
body = ET.parse(folder / "fieldServiceSkid.i3d")
atlas_ids = {f.get("fileId"): f.get("filename") for f in body.findall("Files/File")}
plate = body.find(".//Scene//Shape[@name='mesh_39_0']")
textures = [body.find(f"Materials/Material[@materialId='{mid}']/Texture") for mid in plate.get("materialIds").split()]
assert [atlas_ids[tex.get("fileId")] for tex in textures] == ["servicePanels.dds", "tankPlates.dds"]

# Check the ID bands on the actual compressed tank and reel prints. Each
# numbered pair should carry the same ink and remain distinct from the others.
with Image.open(folder / "tankPlates.dds") as image:
    assert image.size == (1024, 1024)
    labels = np.asarray(image)[:, :, :3].astype(float)
inks = []
for circuit in range(4):
    y, x = 8 + 136 * (circuit // 2), 8 + 256 * (circuit % 2)
    tank = np.median(labels[y + 10:y + 107, x + 10:x + 58], axis=(0, 1))
    y = 8 + circuit * 100
    reel = np.median(labels[y + 17:y + 69, 571:608], axis=(0, 1))
    assert np.linalg.norm(tank - reel) < 15, circuit
    assert all(np.linalg.norm(tank - previous) > 85 for previous in inks)
    inks.append(tank)

# Check the game asset after BC7 encoding. Red is sparse abrasion, green is finish,
# blue is soil. In file order the two side views are at the top, roof and belly at the bottom.
texture = folder / "skidSurface.dds"
with texture.open("rb") as stream:
    header = stream.read(148)
assert header[84:88] == b"DX10" and struct.unpack_from("<I", header, 128)[0] == 98  # BC7_UNORM
# GIANTS textureTool ends the chain at one 4x4 compression block.
assert struct.unpack_from("<I", header, 28)[0] == 10
assert texture.stat().st_size == 148 + sum((2048 >> level) ** 2 for level in range(10))
with Image.open(texture) as image:
    assert image.size == (2048, 2048)
    wear, finish, dirt = np.asarray(image)[:, :, :3].transpose(2, 0, 1)
assert 0.002 < (wear > 120).mean() < 0.12 and finish.std() > 8
for x in (12, 1036):
    flank = dirt[:640, x:x + 1000]
    assert flank[480:585].mean() > flank[82:212].mean() + 65
assert dirt[1300:2010, 1040:].mean() > dirt[1300:2010, :1000].mean() + 65

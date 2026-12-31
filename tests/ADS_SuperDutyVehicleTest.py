"""Check WB-600 mounting, moving parts, fluid bays, weather, lighting and distance models."""
import math
from pathlib import Path
import xml.etree.ElementTree as ET

import numpy as np
from PIL import Image


path = "objects/superDutyWorkshop/superDutyWorkshop.xml"
desc = ET.parse("modDesc.xml")
assert desc.find(f"storeItems/storeItem[@xmlFilename='{path}']") is not None
bed_joints = ["RMCBed", "ArFrameP", "Normal", "Picape01SemLuz_CabSimples_VincoMods"]
for bed_joint in bed_joints:
    assert desc.find(f"jointTypes/jointType[@name='{bed_joint}']") is not None
vehicle = ET.parse(path).getroot()
vehicle_type = desc.find(f"vehicleTypes/type[@name='{vehicle.get('type')}']")
assert vehicle_type.get("parent") == "baseAttachable"
assert {"tensionBelts", "adsDailyShutters", "adsMobileServiceWorkshop"} <= {
    s.get("name") for s in vehicle_type.findall("specialization")}
specs = [s.get("name") for s in vehicle_type.findall("specialization")]
assert specs.index("fillUnit") < specs.index("adsServiceMaterial") < specs.index("adsServiceFluids")
assert specs.index("adsDailyShutters") < specs.index("adsFieldServiceSkid") < specs.index("adsServiceFluids")
assert Path(vehicle.findtext("storeData/image")).is_file()
filename = Path(vehicle.findtext("base/filename"))
model = ET.parse(filename)
assert (filename.parent / model.find("Shapes").get("externalShapesFile")).is_file()
for item in model.findall("Files/File"):
    resource = item.get("filename")
    if resource.startswith("$data/"):
        assert resource in {"$data/shaders/vehicleShader.xml", "$data/shared/default_normal.dds",
                            "$data/shared/detailLibrary/metallic/clear_diffuse.dds",
                            "$data/shared/detailLibrary/metallic/clear_specular.dds"}
    else:
        assert (filename.parent / resource).is_file()
scene = model.find("Scene")
root = scene[0]
assert len(scene) == 1 and root.get("dynamic") == root.get("compound") == "true"
# The engine counts the root shape too. The belt trigger is independent.
# A larger compound loads visually but fails addToPhysics.
compound_size = int(root.tag == "Shape") + len(root.findall(".//Shape[@compoundChild='true']"))
assert compound_size <= 40, f"SU-400 compound uses {compound_size} shapes (FS25 maximum 40)"
mapped = {}
for mapping in vehicle.findall("i3dMappings/i3dMapping"):
    component, indices = mapping.get("node").split(">")
    node = scene[int(component)]
    for index in indices.split("|"):
        node = node[int(index)]
    key = mapping.get("id")
    assert key not in mapped
    mapped[key] = node

# The service body uses real hand tools at their native scale. Parked hoses
# are separate meshes and the four upper guns share the rear shutter.
fluids = vehicle.find("adsServiceFluids")
assert mapped[fluids.get("accessPlane")] in list(root)
holders = vehicle.findall("handToolHolders/handToolHolder")
units = vehicle.findall(".//fillUnits/fillUnit")
skid = ET.parse("objects/fieldServiceSkid/fieldServiceSkid.xml")
assert len(holders) == 9 and len(units) == len(fluids) == 7
skid_units = skid.findall(".//fillUnits/fillUnit")
assert len(skid_units) == 7
assert [unit.get("capacity") for unit in units[:5]] == [unit.get("capacity") for unit in skid_units[:5]]
assert [unit.get("capacity") for unit in skid_units[5:]] == ["120", "60"]
assert [unit.get("capacity") for unit in units[5:]] == ["160", "80"]
socket = mapped["workshopPowerOutlet"]
assert socket in list(root) and socket.get("rotation") == "0 90 0"
assert socket[0].get("name") == "plugMount" and socket[1] == mapped["endPlug"]
assert socket[1].get("visibility") == "false"
outlet = ET.parse("objects/powerOutlets/wallOutletPlaceable.i3d").find("Scene")[0][0]
assert outlet[3].get("name") == "plugMount" and socket[0].get("translation") == outlet[3].get("translation")
assert not any(n.get("name", "").startswith("ADSSKIDGUN_") for n in root.iter())
digits = {f"digit{pos}_{value}" for pos in range(1, 4) for value in range(10)}
for index, key in enumerate(("MotorOil", "Utto", "Hydraulic", "Coolant", "Diesel")):
    config = fluids.find("hydraulicOil" if key == "Hydraulic" else key[0].lower() + key[1:])
    assert int(config.get("fillUnitIndex")) == index + 1
    assert config.get("bayIndex") == (None if key == "Diesel" else "5")
    unit = units[index]
    original = skid_units[index]
    assert unit.get("fillTypes") == original.get("fillTypes")
    assert unit.find("fillRootNode").get("node") == config.get("filler") == "skidFill" + key
    assert mapped[config.get("filler")] in list(root)
    holder = holders[index]
    assert holder.find("holder").get("type") == "ADSSKIDGUN_" + key.upper()
    tool = Path(holder.findtext("spawnedHandToolFilename"))
    assert tool.name == "skidGun" + key + ".xml" and tool.is_file()
    mount = mapped[holder.find("holder").get("node")]
    assert mount.get("name") == "skidHolder" + key and mount.get("scale", "1 1 1") == "1 1 1"
    outlet = mapped[config.get("outlet")]
    assert outlet.get("name") == "skidHose" + key and outlet.get("rotation") == "0 180 0"
    assert float(config.get("hoseLeadLength")) > 0
    hose = mapped[config.get("stowedHose")]
    assert hose.get("name") == "skidStowedHose" + key and hose.find("Shape") is not None
    display = mapped[config.get("display")]
    assert display.get("name") == "skidDisplay" + key
    assert {node.get("name") for node in display} == digits | {"unitL"}
    assert all(node.get("visibility") == "false" for node in display)

# Holder order is part of native save/stream identity. The two non-fluid
# tools have real outlets but consume no fill-unit indices.
daily = ET.parse("objects/ivecoDaily/daily.xml").findall("handToolHolders/handToolHolder")
for holder, template in zip(holders, daily):
    assert holder.find("holder").get("type") == template.find("holder").get("type")
    assert holder.findtext("spawnedHandToolFilename") == template.findtext("spawnedHandToolFilename")
    assert Path(holder.findtext("spawnedHandToolFilename")).is_file()
    assert mapped[holder.find("holder").get("node")] in list(root)
for key in ("AirGun", "Charger"):
    parked = mapped["skidParked" + key]
    assert parked.find("Shape") is not None
    assert float(mapped["skidHolder" + key].get("translation").split()[0]) > .9
assert mapped["skidCablesStart"].get("translation") != mapped["skidCablesStartNegative"].get("translation")
for key in ("skidHoseAirGun", "skidCablesStart", "skidCablesStartNegative"):
    assert mapped[key].get("rotation") == "0 90 0"
for i, kind in enumerate(("Oil", "Coolant"), 6):
    tank = fluids.find("used" + kind)
    assert int(tank.get("fillUnitIndex")) == i and tank.get("bayIndex") is None
    port = tank.get("outlet")
    assert units[i - 1].find("fillRootNode").get("node") == port == "skidWaste" + kind + "Port"
    assert units[i - 1].get("fillTypes") == skid_units[i - 1].get("fillTypes")
    assert mapped[port].get("rotation") == "0 180 0"
    assert math.dist(*[list(map(float, mapped[k].get("translation").split()))
                       for k in (port, "skidHolderWaste" + kind)]) < .02
for i, (key, button) in enumerate((("skidLightSwitch", "Work light rocker button"),
                                   ("workshopCranePoint", "Crane rocker pad"),
                                   ("workshopCraneWinchPoint", "Winch rocker pad"))):
    point = mapped[key]
    assert point in list(root) and point.get("rotation") == "0 180 0"
    assert point.find(f"Shape[@name='{button}']") is not None
    assert math.dist(list(map(float, point.get("translation").split())), [(i - 1) * .119, .993, -1.185]) < .001
lights = mapped["skidWorkLights"]
assert lights in list(root) and lights.get("visibility") == "false"
assert len(lights.findall("Light")) == 5  # Four work lamps and the service panel.
for bay in ("Air", "Tools", "Cargo", "Rear"):
    beam = lights.find(f"Light[@name='skidWorkBeam{bay}']")
    origin = lights.find(f"TransformGroup[@name='skidWorkLight{bay}']")
    assert beam.get("translation") == origin.get("translation")
    pitch, yaw, _ = map(math.radians, map(float, beam.get("rotation").split()))
    # Check where the axis meets the ground with the support legs down.
    height = float(beam.get("translation").split()[1]) + .42
    throw = height / -math.sin(pitch)
    assert 0 < throw < float(beam.get("range")) and .7 < throw * math.cos(pitch) < 1.65
    group = mapped["skidBayLight" + bay]
    assert group.get("name") == "skidBayLight" + bay and group in list(lights)
    assert group.get("visibility") == "false" and len(group) == 1
    inside = group.find(f"Light[@name='skidBayBeam{bay}']")
    tilt, heading, _ = map(math.radians, map(float, inside.get("rotation").split()))
    assert math.cos(yaw - heading) < -.95 and math.sin(tilt) < -.65
    assert float(inside.get("range")) < 2 and float(inside.get("clipDistance")) <= 25
    assert inside.get("castShadowMap") != "true"
panel = lights.find("Light[@name='skidWorkBeamPanel']")
assert float(panel.get("range")) < 1 and panel.get("emitSpecular") == "false"
indicator = lights.find("Shape[@name='Work light rocker indicator']")
symbol = mapped["skidLightSwitch"].find("Shape[@name='Work light rocker lens symbol']")
assert indicator.get("shapeId") == symbol.get("shapeId")
assert indicator.get("materialIds") == lights.find(".//Shape[@name='Work light Air LEDs']").get("materialIds")
drawer = mapped["workshopAnimToolDrawerTools"]
assert [node for node in root.iter("TransformGroup") if node.get("name", "").startswith("Tool drawer | ")] == [drawer]
shelf = mapped["workshopToolShelf"]
assert shelf in list(root) and shelf.get("name") == "workshopToolShelf"
assert shelf.get("rotation") == "0 90 0" and shelf.get("translation") == "0.735 1.457 -0.2725"
assert mapped["workshopShelfLocker"] in list(root)
assert mapped["workshopShelfLocker"].get("translation") == "1.02 1.53 -0.2725"
insert = drawer.find("TransformGroup[@name='Field Service 620 | fitted insert']")
case = ET.parse("objects/toolBox/fieldService620.i3d")
for name in ("wrenchNode", "ratchetNode", "filterPliersNode"):
    anchor = mapped[name]
    assert anchor in list(insert) and len(anchor) == 0
    source = case.find(f".//TransformGroup[@name='{name}']")
    assert anchor.get("translation") == source.get("translation")
    for a, b in zip(anchor.get("rotation").split(), source.get("rotation").split()):
        assert abs(math.remainder(float(a) - float(b), 360)) < .001
locker, handle = mapped["workshopDrawerLocker"], mapped["workshopToolDrawerPoint"]
assert locker in list(drawer) and handle in list(drawer)
# The silver pull spans 41 mm in front of the drawer origin. Keep the
# interaction on its lip to avoid parallax when looking down from above.
hx, hy, hz = map(float, handle.get("translation").split())
assert abs(hx) < .005 and abs(hy - .021) < .005 and -.051 <= hz <= -.041
assert float(locker.get("translation").split()[2]) - hz > .24

joint = vehicle.find(".//inputAttacherJoint")
assert joint.get("jointType") == "RMCBed"
agent = vehicle.find("ai/agentAttachment")
assert agent.get("jointNode") == joint.get("node") and agent.get("useSize") == "true"
assert mapped[joint.get("node")].get("translation") == "0 0.90755 0.27044"
joints = vehicle.findall(".//inputAttacherJoint")
# Savegames store the joint index, so the RMC joint stays first.
assert [j.get("jointType") for j in joints] == bed_joints
assert mapped[joints[1].get("node")].get("rotation") == "0 90 0"
assert all(j.get(k + "LimitScale") == "0 0 0" for j in joints for k in ("lowerRot", "upperRot", "lowerTrans", "upperTrans"))
support = vehicle.find("attachable/support")
assert support.get("delayedOnAttach") == "false"
closure_time = float(joint.get("smoothAttachTime", "0.5"))
clips = {a.get("name"): a for a in vehicle.findall("animations/animation")}
legs = clips[support.get("animationName")]
assert len(clips) == 8 and "workshopToolDrawer" not in clips
shutter = clips["workshopToolShutter"]
for name in ("workshopAnimToolDrawerTools", "workshopAnimDrawerIntermediateGuide", "workshopAnimDrawerIntermediateGuide001"):
    frames = shutter.findall(f"part[@node='{name}']")
    assert [float(p.get("time")) for p in frames[:2]] == [0, .5]
    assert frames[0].get("translation") == frames[1].get("translation") != frames[-1].get("translation")
    assert float(frames[-1].get("time")) == max(float(p.get("time")) for p in shutter.findall("part"))
assert {s.get("linkNode") for s in shutter.findall("sound")} == {"workshopToolShutterPoint", "workshopToolDrawerPoint"}
distant = set(root.find("TransformGroup[@name='TransportLOD']").iter())

# The lens changes with distance, but each powered insert must remain independently
# switchable. Check exported colours because the converter clamps channels above 1.
materials = {m.get("materialId"): m for m in model.findall("Materials/Material")}
# The two stock palettes use independent slots, including the distant shell.
lower = vehicle.find("baseColorConfigurations")
upper = vehicle.find("designColorConfigurations")
assert lower.get("useDefaultColors") == "true"
assert [n.get("materialTemplateName") for n in lower.findall("baseColorConfiguration")] == [
    "VOLVO_RED1", "VOLVO_BLACK1", "VOLVO_PURPLE1", "VOLVO_BM_GREEN1", "VOLVO_YELLOW1", "VOLVO_GREY1"]
assert [n.attrib for n in upper.findall("designColorConfiguration")] == [
    n.attrib for n in skid.findall("baseColorConfigurations/baseColorConfiguration")]
slots = [config.find("material").get("materialSlotName") for config in (lower, upper)]
assert len(set(slots)) == 2
paint_ids = {}
paint_masks = {}
for slot in slots:
    paint = model.find(f"Materials/Material[@name='{slot}']")
    assert paint.find("CustomParameter[@name='colorScale']") is not None
    assert paint.find("Normalmap") is not None and paint.find("Glossmap") is not None
    mask = paint.find("Glossmap").get("fileId")
    assert model.find(f"Files/File[@fileId='{mask}']").get("filename").endswith("_vmask.dds")
    assert paint.find("CustomParameter[@name='scratches_dirt_snow_wetness']").get("value") == "0 0 0 0"
    assert model.find(f"Files/File[@fileId='{paint.get('customShaderId')}']").get("filename") == "$data/shaders/vehicleShader.xml"
    paint_ids[slot] = paint.get("materialId")
    paint_masks[slot] = mask
far = root.find(".//Shape[@name='SD4_Transport_LOD1']")
assert set(paint_ids.values()) <= set(far.get("materialIds").split(","))
# The two weather profiles share the base atlas. Sheltered equipment only has UV0.
original = model.find("Materials/Material[@name='SD4_Workshop']")
exterior = model.find("Materials/Material[@name='SD4_Workshop exterior']")
for texture in ("Texture", "Normalmap", "Glossmap"):
    assert exterior.find(texture).get("fileId") == original.find(texture).get("fileId")
atlas_mask = exterior.find("Custommap[@name='workshopWeatherMask']").get("fileId")
assert model.find(f"Files/File[@fileId='{atlas_mask}']").get("filename").endswith("workshop_vmask.dds")
shader_path = model.find(f"Files/File[@fileId='{exterior.get('customShaderId')}']").get("filename")
shader = ET.parse(filename.parent / shader_path)
assert shader.find("Parameters/Parameter[@name='scratches_dirt_snow_wetness']").get("type") == "float4"
assert shader.find("Textures/Texture[@name='workshopWeatherMask']") is not None
assert original.get("customShaderId") == exterior.get("customShaderId")
assert original.get("customShaderVariation") == "sheltered"
assert original.find("Custommap[@name='workshopWeatherMask']").get("fileId") == atlas_mask
assert original.find("Custommap[@name='roadMask']") is None
assert original.find("CustomParameter[@name='scratches_dirt_snow_wetness']").get("value") == "0 0 0 0"
assert 0 < float(original.find("CustomParameter[@name='soilResponse']").get("value")) <= 0.25
assert "road" not in shader.find("Variations/Variation[@name='sheltered']").get("groups").split()
# On the UV0 atlas, green selects the exposed substrate. Sample the compressed
# tiles away from their gutters, including a hose, EPDM, a grip, aluminium and brass.
with Image.open(filename.parent / model.find(f"Files/File[@fileId='{atlas_mask}']").get("filename")) as atlas:
    substrate = np.asarray(atlas.getchannel("G"))
    assert atlas.size == (2048, 2048)
    for x, y in ((448, 1280), (448, 1088), (1344, 1728), (1024, 1600)):
        assert substrate[y-40:y+40, x-40:x+40].max() < 30
    for x, y in ((1216, 1600), (1472, 1216)):
        assert substrate[y-40:y+40, x-40:x+40].mean() > 200
# Both paint slots and the exposed trim follow the same projection across the
# wheel arches, closed shutters and roof, including the transport LOD.
for slot in slots:
    assert model.find(f"Materials/Material[@name='{slot}']").get("customShaderVariation") == "vmaskUV2"
body_mask = paint_masks[slots[0]]
assert body_mask == paint_masks[slots[1]] and body_mask != atlas_mask
trim = model.find("Materials/Material[@name='SD4_Workshop road spray']")
assert trim.get("customShaderId") == exterior.get("customShaderId")
assert trim.find("Custommap[@name='workshopWeatherMask']").get("fileId") == atlas_mask
assert trim.find("Custommap[@name='roadMask']").get("fileId") == body_mask
variation = shader.find(f"Variations/Variation[@name='{trim.get('customShaderVariation')}']")
assert variation.find("UvUsages/UvUsage[@textureName='roadMask']").get("uvType") == "uv1"
assert trim.get("materialId") in far.get("materialIds").split(",")
for part in ("Painted side | LH", "Painted side | RH", "Skirt hatch", "Tail assembly"):
    assert root.find(f".//Shape[@name='{part} - Workshop']").get("materialIds") == trim.get("materialId")
    assert root.find(f".//Shape[@name='{part} - mainPaint']").get("materialIds") == paint_ids[slots[0]]
assert root.find(".//Shape[@name='Service body - upper - Workshop']").get("materialIds") == trim.get("materialId")
assert root.find(".//Shape[@name='Service body - upper - adsWorkshopCanopy']").get("materialIds") == paint_ids[slots[1]]
mask_path = model.find(f"Files/File[@fileId='{body_mask}']").get("filename")
with Image.open(filename.parent / mask_path) as road:
    red = np.asarray(road.getchannel("R")) / 255.0
    blue = np.asarray(road.getchannel("B")) / 255.0
    lateral = (np.arange(road.width) + 0.5) / road.width - 0.5
    assert road.size == (2048, 1024)
    row = np.arange(road.height)[:, None] + 0.5
    v = 1 - row / road.height
    height = np.where(v < 0.96 / 2.32, 0.30 + 2.32 * v, 1.26 + (v - 0.96 / 2.32) / 0.355)
# FS25 caps the wear input at 0.95 and blends across a 0.05 mask interval.
# Inspect the packed mask, since thin marks can disappear during compression.
assert float(vehicle.find("wearable").get("wearDuration")) > 0
assert shader.find("Parameters/Parameter[@name='wearResponse']").get("type") == "float2"
assert red.max() < 1
for left, right in ((64, 604), (765, 1283), (1331, 1646), (1669, 1984)):
    slats = red[347:584, left:right]
    light = np.clip((slats - 0.50) / 0.05, 0, 1).mean()
    full = np.clip((slats - 0.05) / 0.05, 0, 1).mean()
    assert 0 < light < full < 0.05 and full > 0.005
wear = np.clip((red - 0.05) / 0.05, 0, 1)
for region in (wear[20:218, 25:230], wear[535:618, 780:1269], wear[624:816, 780:1269],
               wear[610:900, 37:702], wear[610:900, 1346:2011]):
    assert 0.004 < region.mean() < 0.06
# At maximum dirt the FS25 vehicle shader clamps 3 * blue to [0, 1].
# Check the roof, rear and both side shutters, keeping more spray near the sill.
coverage = np.minimum(3 * blue, 1)
roof_dust = coverage[30:214, 24:225].mean()
assert 0.10 < roof_dust < 0.27
# The underbody has a separate plan projection. Wheel liners catch more
# spray than the centre rails. Sliding tubes stay cleaner than the pads.
rail_dirt = coverage[24:200, 414:430].mean()
assert roof_dust < rail_dirt
for liner in (coverage[95:180, 363:397], coverage[95:180, 531:565]):
    assert liner.mean() > rail_dirt + 0.15
assert coverage[213:221, 1788:1887].mean() > coverage[34:175, 1810:1860].mean() + 0.25
for left, right in ((40, 710), (810, 1238), (1340, 1990)):
    bands = [coverage[a:b, left:right].mean() for a, b in ((312, 355), (355, 435), (435, 512), (512, 580))]
    assert 0.08 < bands[0] < bands[1] < bands[2] < bands[3] < 0.85
    assert bands[3] > 2.5 * bands[0] and coverage[435:580, left:right].std() > 0.12
for side in (-1, 1):
    longitudinal = side * lateral * 7.28 - 2.14
    radius = np.hypot(longitudinal, height - 0.577)
    arch = blue[(radius > 0.53) & (radius < 0.61)]
    panel = (longitudinal > 0.68) & (longitudinal < 1.29)
    sill = blue[panel & (height > 0.60) & (height < 0.82)]
    top = blue[panel & (height > 1.08) & (height < 1.22)]
    assert arch.mean() > sill.mean() > top.mean() + 0.08
    assert np.minimum(3 * arch, 1).mean() > 0.85 and top.std() > 0.05
for part in ("skidCraneMast", "Telescopic leg | 0 - Workshop", "CargoTray | moving deck - Workshop"):
    assert root.find(f".//Shape[@name='{part}']").get("materialIds") == exterior.get("materialId")
assert root.find(".//Shape[@name='Air and power station - Workshop']").get("materialIds") == original.get("materialId")
# Only the protected equipment uses the low-dust profile without road UVs.
sheltered = {
    "ADS JP1200 | 12 V starting pack", "skidParkedCharger", "Air and power station",
    "skidParkedAirGun", "Tank group - approximate envelopes", "Hand tools | pegboard",
    "Service chest | frame", "Drawer intermediate guide", "Drawer intermediate guide.001",
    "Tool drawer | TOOLS", "skidStowedHoseCoolant", "skidStowedHoseHydraulic",
    "skidStowedHoseMotorOil", "skidStowedHoseUtto",
}
for part in scene.iter("Shape"):
    for mid in part.get("materialIds").split(","):
        mat = materials[mid]
        if mat.get("name") in ("physics", "Tank levels | pale green segments"):
            continue
        if mat == original:
            assert part.get("name") in {name + " - Workshop" for name in sheltered}
            continue
        assert mat.find("CustomParameter[@name='scratches_dirt_snow_wetness']") is not None, part.get("name")
        if mid in paint_ids.values():
            continue
        assert mat.get("customShaderId") == exterior.get("customShaderId")
        assert mat.find("Custommap[@name='roadMask']").get("fileId") == body_mask
        profile = shader.find(f"Variations/Variation[@name='{mat.get('customShaderVariation')}']")
        assert profile.find("UvUsages/UvUsage[@textureName='roadMask']").get("uvType") == "uv1"
        response = float(mat.find("CustomParameter[@name='soilResponse']").get("value"))
        assert 0 < response <= (0.50 if mat.get("emissiveColor") else 1)
        scuff, metal = map(float, mat.find("CustomParameter[@name='wearResponse']").get("value").split())
        if mat.get("emissiveColor") or mat.get("name") == "SD4_Station LCD":
            assert scuff == metal == 0
        else:
            assert 0 < scuff <= 1 and 0 <= metal <= 1
        if mat.get("alphaBlending") == "true" or mat.get("name") == "SU-400 rocker polymer":
            assert metal == 0
cover = model.find("Materials/Material[@name='SD4_Tail smoked acrylic']")
assert cover.get("alphaBlending") == "true"
cover_soil = float(cover.find("CustomParameter[@name='soilResponse']").get("value"))
for name in ("SD4_Tail amber prisms", "SD4_Tail ruby prisms", "SD4_Tail clear prisms", "lampBrake", "lampReverse", "lampTurn"):
    insert = model.find(f"Materials/Material[@name='{name}']")
    assert float(insert.find("CustomParameter[@name='soilResponse']").get("value")) < 0.2 * cover_soil
for side in ("LH", "RH"):
    panel = root.find(f".//Shape[@name='Painted side | {side} - mainPaint']")
    assert panel.get("materialIds") == paint_ids[slots[0]]
for bay, action in (("Cargo tray", "Cargo"), ("Fluids", "Fluid"), ("Tool chest", "Tool"), ("Air and power", "Air")):
    lod = root.find(f".//TransformGroup[@name='{bay} curtain LOD']")
    assert len(lod) == 2 and len(lod[0]) == 20
    assert float(lod.get("lodDistance").split()[1]) >= 38
    assert lod[1] == mapped[f"workshop{action}ShutterFar"] and lod[1].get("materialIds") == paint_ids[slots[1]]
    # The upper edge must remain fixed as the distant curtain follows the same handle.
    clip = clips[f"workshop{action}Shutter"]
    handle = root.find(f".//Shape[@name='{bay} - lamella 01']")
    assert handle.get("materialIds") == trim.get("materialId")
    assert root.find(f".//Shape[@name='Shutter | {bay} - Workshop']").get("materialIds") == trim.get("materialId")
    assert len({panel.get("shapeId") for panel in [*lod[0], lod[1]]}) == 21
    tracked = {p.get("time"): float(p.get("translation").split()[1])
               for p in clip.findall("part") if mapped[p.get("node")] == handle}
    panels = {p.get("time"): p for p in clip.findall("part") if mapped[p.get("node")] == lod[1]}
    assert panels.keys() == tracked.keys() and len(panels) > 1
    for time, p in panels.items():
        scale = float(p.get("scale").split()[1])
        center = float(p.get("translation").split()[1])
        assert scale > 0 and abs(center + .01556 * scale - .686) < .001
        assert abs(center - .01751 * scale - tracked[time] - .0151) < .006
    for slat in range(2, 22):
        panel = root.find(f".//Shape[@name='{bay} - lamella {slat:02}']")
        assert panel == lod[0][slat - 2] and panel.get("materialIds") == paint_ids[slots[1]]
painted = [node for node in drawer.iter("Shape") if node.get("materialIds") in paint_ids.values()]
assert len(painted) == 1 and painted[0].get("materialIds") == paint_ids[slots[1]]

options = vehicle.find("lights/beaconLightConfigurations")
assert options.get("isYesNoOption") == "true"
off, on = options.findall("beaconLightConfiguration")
assert off.get("isDefault") == "true" and off.find("beaconLight") is None
assert on.get("price") == "200" and on.get("saveId") != off.get("saveId")
beacons = on.findall("beaconLight")
assert len(beacons) == 4
corners = set()
for beacon in beacons:
    assert beacon.get("filename") == "$data/shared/assets/beaconLights/lizard/beaconLight19.xml"
    assert beacon.get("variationName") == "BLINK" and beacon.get("useRealLights") == "false"
    mount = mapped[beacon.get("node")]
    assert mount in list(root.find("TransformGroup[@name='Warning beacons']"))
    x, y, z = map(float, mount.get("translation").split())
    assert 0.94 < abs(x) < 1.01 and math.isclose(y, 2.0865)
    # Each optional flash uses its own short-range light, dark without the kit.
    flash = mapped[beacon.get("realLight")]
    assert flash.tag == "Light" and flash.get("type") == "point"
    assert flash.get("visibility") == "false" and flash.get("castShadowMap") != "true"
    assert len(flash) == 0 and 0 < float(flash.get("range")) < 3
    fx, fy, fz = map(float, flash.get("translation").split())
    assert x == fx and z == fz and 0 < fy - y < .15
    red, green, blue = map(float, flash.get("color").split())
    assert red > green > blue
    corners.add((x > 0, z > 0))
assert len(corners) == 4

signals = {}
turn_profile = shader.find("Variations/Variation[@name='turnSignal']")
assert {"SU_ROAD_MASK", "SU_DIRECT_SURFACE", "SU_TURN_SIGNAL"} <= set("".join(turn_profile.itertext()).split())
emission = shader.find(".//CodeInjection[@position='EMISSIVE_FS']").text
assert "#if defined(SU_TURN_SIGNAL)" in emission and "frac(cTime_s)" in emission
for signal in ("lampBrake", "lampTail", "lampTurn", "lampReverse"):
    # Separate UVs keep the active inserts aligned with the two different lens masks.
    assert mapped[signal + "Left"].get("shapeId") != mapped[signal + "Right"].get("shapeId")
with Image.open(filename.parent / "textures/plateLamp_vmask.dds") as lamp_mask:
    lamp_dirt = np.asarray(lamp_mask.getchannel("B"))
    assert lamp_dirt.mean() > 20 and lamp_dirt.std() > 5
    assert 0 < (np.asarray(lamp_mask.getchannel("R")) > 13).mean() < 0.03
for light in vehicle.findall("lights/*/*[@node]"):
    key = light.get("node")
    insert = mapped[key]
    assert insert.tag == "Shape" and insert not in distant and insert.get("name") == key
    assert light.get("toggleVisibility") == "true" and insert.get("visibility") == "false"
    material = materials[insert.get("materialIds")]
    assert (material.get("customShaderVariation") == "turnSignal") == light.tag.startswith("turnLight"), key
    signals[key] = tuple(map(float, material.get("emissiveColor").split()))
for side in ("Left", "Right"):
    assert signals["lampBrake" + side][0] > signals["lampTail" + side][0] > 0
    red, green, blue = signals["lampTurn" + side][:3]
    assert red > green > blue
    assert min(signals["lampReverse" + side][:3]) > 0
    for kind, tag in (("Tail", "light"), ("Brake", "brakeLight"), ("Reverse", "reverseLight"), ("Turn", "turnLight"+side)):
        key = "road" + kind + side
        assert vehicle.find(f"lights/realLights/high/{tag}[@node='{key}']") is not None
        beam = mapped[key]
        assert beam.tag == "Light" and beam.get("type") == "spot"
        assert beam.get("translation").split()[0] == mapped["lamp"+kind+side].get("translation").split()[0]
        assert float(beam.get("rotation").split()[0]) < 0
        if kind == "Reverse":
            down = -math.radians(float(beam.get("rotation").split()[0]))
            height = float(beam.get("translation").split()[1]) + .42
            assert 0 < height / math.sin(down) < float(beam.get("range"))
            assert 1 < height / math.tan(down) < 3
    for profile in ("low", "high"):
        assert vehicle.find(f"lights/realLights/{profile}/light[@node='licensePlateBeam{side}']") is not None
    assert mapped["licensePlateBeam"+side].tag == "Light"
    assert vehicle.find(f"lights/sharedLight[@linkNode='licensePlateLamp{side}']") is not None

plate = vehicle.find("licensePlates/licensePlate[@position='BACK']")
assert mapped[plate.get("node")].get("rotation") == "0 180 0"
plate_x, plate_y, plate_z = map(float, mapped[plate.get("node")].get("translation").split())
assert plate_z < -1.29
# The stock plateNumberLight01 lens extends 28.22 mm towards the plate.
# Keep both lamps seated on the adapter and clear of every supported frame.
_, right, _, left = map(float, plate.get("placementArea").split())
for side, sign, half_width in (("Left", 1, left), ("Right", -1, right)):
    housing = mapped["licensePlateLamp" + side]
    x, y, z = map(float, housing.get("translation").split())
    assert housing.get("rotation") == f"-90 0 {90 * sign}"
    assert math.isclose(y, plate_y) and math.isclose(z, -1.294)
    assert math.isclose((x - plate_x) * sign, .195) and abs(x - plate_x) > half_width + .02822
    beam = mapped["licensePlateBeam" + side]
    bx, by, bz = map(float, beam.get("translation").split())
    pitch, yaw, roll = map(float, beam.get("rotation").split())
    assert pitch == roll == 0 and math.isclose(by, plate_y) and bz < plate_z
    assert abs(math.degrees(math.atan2(bx - plate_x, bz - plate_z)) - yaw) < .2
    assert beam.get("emitSpecular") == "false" and float(beam.get("range")) < .45

for name, clip in clips.items():
    if clip is not legs:
        assert mapped[name + "Point"] not in distant
    previous = {}
    for part in clip.findall("part"):
        obj = mapped[part.get("node")]
        assert obj not in distant, (name, obj.get("name"))
        if clip.get("isKeyframe") == "true":
            time = float(part.get("time"))
            fields = set(part.attrib) - {"time", "node"}
            if obj not in previous:
                assert time == 0
            else:
                last, attrs = previous[obj]
                assert time > last and attrs == fields
            previous[obj] = time, fields
# The diesel filler belongs to the static body but only participates in
# fill-trigger queries. FS25 checks bit 30 on the exact fill shape itself.
diesel_inlet = mapped[units[4].find("exactFillRootNode").get("node")]
assert diesel_inlet.get("compoundChild") == "true" and diesel_inlet.tag == "Shape"
assert int(diesel_inlet.get("collisionFilterGroup"), 0) == 1 << 30
assert int(diesel_inlet.get("collisionFilterMask"), 0) == 1 << 29
assert diesel_inlet.get("translation") == mapped[fluids.find("diesel").get("filler")].get("translation")
for node in root.iter("Shape"):
    if node.get("compoundChild") == "true":
        assert node not in distant
        if node is diesel_inlet:
            continue
        # Only the roof blocks precipitation. The other shapes keep their native filters.
        extra = 0x40 if node.get("name") == "colRoof" else 0
        assert int(node.get("collisionFilterGroup"), 0) == (int(root.get("collisionFilterGroup"), 0) | extra)
        assert node.get("collisionFilterMask") == root.get("collisionFilterMask")
assert root.find(".//Shape[@name='colRoof']").get("compoundChild") == "true"
bending = vehicle.find("foliageBending/bendingNode")
assert float(bending.get("minX")) <= -1.07 and float(bending.get("maxX")) >= 1.07
assert float(bending.get("minZ")) <= -1.28 and float(bending.get("maxZ")) >= 1.30
for clip in (legs, clips["workshopCrane"], clips["workshopCraneWinch"]):
    duration = max(float(part.get("time", part.get("endTime"))) for part in clip.findall("part"))
    assert clip.find("sound[@endTime]") is not None
    for effect in clip.findall("sound"):
        assert 0 < float(effect.get("startTime")) < float(effect.get("endTime", duration)) <= duration
        assert effect.get("template") and float(effect.get("volumeScale")) < 1
for sound in vehicle.findall("animations/animation/sound"):
    assert sound.get("linkNode") in mapped
    if sound.get("file"):
        assert Path(sound.get("file")).is_file()


def keys(clip, node):
    return [p for p in clip.findall("part") if mapped[p.get("node")] is node]


# Both hoists bind the bottom links to the hook. Check each release point as
# well as the original hook keys so a run cannot separate during interpolation.
winch = clips["workshopCraneWinch"]
chain = mapped["workshopAnimSkidcranechains"]
hook = mapped["workshopAnimSkidcranehook"]
assert not keys(winch, chain) and chain.get("scale", "1 1 1") == "1 1 1"
skid_crane = ET.parse("objects/fieldServiceSkid/fieldServiceSkidCrane.i3d")
skid_chain = skid_crane.find(".//Scene//Shape[@name='skidCraneChains']")
skid_hook = skid_crane.find(".//Scene//Shape[@name='skidCraneHook']")
for strands, block in ((chain, hook), (skid_chain, skid_hook)):
    assert strands.get("skinBindNodeIds").split() == [n.get("nodeId") for n in (strands, *strands, block)]
    assert len(strands) == 4 and float(block.get("translation").split()[1]) == -.272
    assert [n.get("name") for n in strands] == [f"skidCraneFeed{i}" for i in range(1, 5)]


def travel_curve(node):
    frames = keys(winch, node)
    assert all("scale" not in p for p in frames)
    return np.array([(float(p.get("time")), float(p.get("translation").split()[1])) for p in frames]).T


hook_time, hook_y = travel_curve(hook)
assert np.allclose(hook_y[[0, -1]], [-.272, -.784])
for run, delay in zip(chain, (.406, .292, .178, .064)):
    times, offsets = travel_curve(run)
    sample = np.union1d(hook_time, times)
    expected = np.minimum(0, np.interp(sample, hook_time, hook_y) + .272 + delay)
    np.testing.assert_allclose(np.interp(sample, times, offsets), expected, atol=1e-6)


# A leg translates out before extending down. Release at first contact, then
# leave clearance over the truck frame by completing the unloaded stroke.
feet = [n for n in root.iter("Shape") if n.get("name").endswith("Foot") and n.get("compoundChild")]
assert len(feet) == 4
for foot in feet:
    stage = next(p for p in root.iter() if foot in list(p))
    tower = next(p for p in root.iter() if stage in list(p))
    shifts = keys(legs, stage)
    end = float(shifts[-1].get("time"))
    contact = end * float(support.get("detachAnimationTime"))
    key = min(shifts, key=lambda p: abs(float(p.get("time")) - contact))
    assert abs(float(key.get("time")) - contact) < .001
    assert math.isclose(float(key.get("translation").split()[1]), -.588, abs_tol=.001)
    assert math.isclose(float(shifts[-1].get("translation").split()[1]), -1.008, abs_tol=.001)
    assert abs(float(keys(legs, tower)[-1].get("translation").split()[0])) > 1.3
    # On a level surface the pads must retract at least as fast as the
    # native joint closes. Both are linear between consecutive keys.
    parked = float(shifts[-1].get("translation").split()[1])
    lift = float(key.get("translation").split()[1]) - parked
    for part in shifts:
        elapsed = end - float(part.get("time"))
        retracted = float(part.get("translation").split()[1]) - parked
        assert retracted + .001 >= lift * min(elapsed / closure_time, 1), (foot.get("name"), elapsed)

belts = vehicle.find(".//tensionBelts[@jointNode]")
deck = mapped[belts.get("linkNode")]
assert mapped[belts.get("interactionBaseNode")] is deck
rails = next(n for n in root.iter() if deck in list(n))
stroke = keys(clips["workshopCargoTray"], rails)
assert list(map(float, stroke[-1].get("translation").split())) == [-.98, 0, 0]
assert len([n for n in deck if n.get("compoundChild")]) == 5
# The deck colliders and belt joints must react against the same dynamic body.
assert belts.get("jointNode") == "0>"
assert all(b.get("jointNode") is None for b in belts.findall("tensionBelt"))
assert deck.find("Shape[@name='cargoBeltAnchor']") is None
trigger = mapped[belts.get("activationTrigger")]
assert trigger in list(deck) and trigger.get("trigger") == "true"
assert mapped["workshopCargoTrayPoint"] is deck.find("TransformGroup[@name='workshopCargoTrayPoint']")
assert len(belts.findall("tensionBelt")) == 4
for belt in belts.findall("tensionBelt"):
    a, b = mapped[belt.get("startNode")], mapped[belt.get("endNode")]
    assert a in list(deck) and b in list(a)
    assert a.get("rotation") == "0 90 0" and b.get("translation") == "0 0 0.85"

rack_options = vehicle.find("tensionBelts/tensionBeltsConfigurations")
assert rack_options.get("title") == "$l10n_ads_wb600_roofRack"
assert rack_options.get("isYesNoOption") == "true"
off, on = rack_options.findall("tensionBeltsConfiguration")
assert off.get("saveId") == "1" and off.get("isDefault") == "true"
# Old saves lack design9. The original crane stays selected independently of the rack.
standard, bare = vehicle.findall("design9Configurations/design9Configuration")
assert standard.get("isDefault") == "true" and standard.get("saveId") == "standard"
assert bare.get("saveId") == "none" and bare.get("isDefault") != "true"
assert [int(vehicle.findtext("storeData/price")) + int(crane.get("price")) + int(rack.get("price", 0))
        for crane in (standard, bare) for rack in (off, on)] == [29900, 30550, 26000, 26650]
hidden, disabled = set(), set()
for change in bare.findall("objectChange"):
    node = mapped[change.get("node")]
    if change.get("visibilityActive") == "false" and change.get("visibilityInactive") == "true":
        hidden.add(node.get("name"))
    if change.get("compoundChildActive") == "false" and change.get("compoundChildInactive") == "true":
        disabled.add(node.get("name"))
assert hidden == {"Roof crane | recessed mount", "workshopCranePoint", "workshopCraneWinchPoint"}
assert disabled == {"colCraneMast", "colCraneBoom", "colCraneTip"}

rack_changes = {change.get("node"): change.attrib for change in on.findall("objectChange")}
assert rack_changes["roofRack"]["visibilityActive"] == "true"
assert rack_changes["roofRack"]["visibilityInactive"] == "false"
assert rack_changes["roofRackCollision"]["compoundChildActive"] == "true"
assert rack_changes["roofRackCollision"]["compoundChildInactive"] == "false"
rack_collision = mapped["roofRackCollision"]
assert rack_collision in list(root) and rack_collision.get("nonRenderable") == "true"
assert compound_size + int(rack_collision.get("compoundChild") != "true") <= 40
rack_belts = on.find("tensionBelts")
assert rack_belts.get("jointNode") == "0>" and mapped[rack_belts.get("linkNode")] is deck
rack_trigger = mapped[rack_belts.get("activationTrigger")]
assert rack_trigger is mapped["roofRackBeltTrigger"] and rack_trigger.get("trigger") == "true"
assert rack_trigger.get("collisionFilterGroup") == trigger.get("collisionFilterGroup")
assert rack_trigger.get("collisionFilterMask") == trigger.get("collisionFilterMask")
default_pairs = [(b.get("startNode"), b.get("endNode")) for b in belts.findall("tensionBelt")]
rack_entries = rack_belts.findall("tensionBelt")
assert len(rack_entries) == 7
assert [(b.get("startNode"), b.get("endNode")) for b in rack_entries[:4]] == default_pairs
for belt in rack_entries[4:]:
    a, b = mapped[belt.get("startNode")], mapped[belt.get("endNode")]
    assert mapped[belt.get("linkNode")] is mapped["roofRackDeck"]
    assert a in list(mapped["roofRackDeck"]) and b in list(a)
    assert list(map(float, a.get("rotation").split())) == [0, 90, 0]
    x, y, z = map(float, b.get("translation").split())
    assert x == y == 0 and z > 1.2

for i in range(1, 5):
    curtain = mapped[f"cargoCurtain{i}"]
    assert curtain.get("compoundChild") == "true"
    up = keys(clips["workshopCargoShutter"], curtain)[-1]
    assert float(up.get("translation").split()[1]) > 2

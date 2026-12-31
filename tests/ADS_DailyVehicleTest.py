"""Verify the Daily's store preview and figures against the FS25 vehicle configuration."""
import math
from pathlib import Path
import xml.etree.ElementTree as ET
from PIL import Image

root = Path(__file__).resolve().parents[1]
desc = ET.parse(root / "modDesc.xml")
vehicle = ET.parse(root / "objects/ivecoDaily/daily.xml")
assert vehicle.find("storeData/year") is None, "Vehicle Years reads the catalog year via the store item"
assert vehicle.findtext("storeData/brand") == "ADS_IVECO_DAILY"
kind = desc.find('vehicleTypes/type[@name="adsDailyService"]')
assert kind.get("parent") == "car"
assert kind.find('specialization[@name="handToolHolders"]') is None, "car already supplies the holders"
assert kind.find('specialization[@name="adsFieldServiceSkid"]') is not None

# The showroom loads native tools before any ADS registration callback.
model = ET.parse(root / "objects/ivecoDaily/daily.i3d")
scene = model.find("Scene")
paths = {m.get("id"): m.get("node") for m in vehicle.findall("i3dMappings/i3dMapping")}
def mapped_node(key):
    node = scene
    for index in paths[key].replace(">", "|").split("|"):
        node = node[int(index)]
    assert node.get("name") == key, key
    return node


# The straps, player trigger and grip must travel with the physical bed.
belts = vehicle.find("tensionBelts/tensionBeltsConfigurations/tensionBeltsConfiguration/tensionBelts")
tray = mapped_node(belts.get("linkNode"))
assert mapped_node(belts.get("interactionBaseNode")) is tray
# Contact and belt reaction forces must both act on the dynamic chassis.
def check_cargo_surface(node):
    assert node.get("compoundChild") == "true" and node.get("kinematic") is None
    for key in ("collisionFilterGroup", "collisionFilterMask"):
        assert node.get(key) == scene[0].attrib[key]

check_cargo_surface(tray)
for side in ("End", "Side"):
    for index in (0, 1):
        check_cargo_surface(tray.find(f"Shape[@name='cargo{side}Lip{index}']"))
assert belts.get("jointNode") == "0>" and scene[0].get("dynamic") == "true"
assert all(b.get("jointNode") is None for b in belts.findall("tensionBelt"))
assert tray.find("Shape[@name='dailyCargoBeltAnchor']") is None
trigger = mapped_node(belts.get("activationTrigger"))
assert trigger in list(tray) and trigger.get("trigger") == "true"
assert mapped_node("dailyCargoHandle") in list(tray)
assert len(belts.findall("tensionBelt")) == 4
stations = set()
for belt in belts.findall("tensionBelt"):
    start, end = (mapped_node(belt.get(key)) for key in ("startNode", "endNode"))
    assert start in list(tray) and end in list(start)
    x, y, z = map(float, start.get("translation").split())
    assert start.get("rotation") == "0 -90 0" and y > 0
    assert list(map(float, end.get("translation").split())) == [0, 0, 2 * x]
    stations.add(z)
assert len(stations) == 4
slide = vehicle.find("animations/animation[@name='dailyCargoSlide']")
for name, travel in (("dailyCargoTray", 1.1), ("cargoSlides", 0.55)):
    keys = slide.findall(f"part[@node='{name}']")
    assert keys[0].get("translation") == mapped_node(name).get("translation")
    assert math.isclose(float(keys[-1].get("translation").split()[0]) -
                        float(keys[0].get("translation").split()[0]), travel)
for i in range(1, 5):
    name = f"dailyCargoCurtain{i}"
    check_cargo_surface(mapped_node(name))
    keys = vehicle.findall(f"animations/animation[@name='ShutterTools']/part[@node='{name}']")
    assert float(keys[-1].get("translation").split()[1]) >= 2.306

# Both banks use the same two continuous decks. A and B sit on the upper lip.
rack = mapped_node("dailyShelving")
assert [n.get("name") for n in rack[:2]] == ["shelfLower", "shelfUpper"]
lower, upper = [tuple(map(float, child.get("translation").split())) for child in rack[:2]]
assert lower[0] == upper[0] == -0.955 and lower[2] == upper[2] == -4.55
assert upper[1] - lower[1] >= 0.65
for bank, marker in enumerate(("dailyLockerMarkerA", "dailyLockerMarkerB")):
    mx, my, mz = map(float, mapped_node(marker).get("translation").split())
    assert mx < -1 and (mz < -3.55) == (bank == 0) and abs(my - upper[1]) < 0.03
    reach = mapped_node(("skidLockerInteractionLeft", "skidLockerInteractionRight")[bank])
    assert tuple(map(float, reach.get("translation").split())) == (mx, 1.77, mz)

# The deck moves with the tray. Its accent and mat are shared with the shelves,
# while the telescopic rails have their own animation and no coloured inserts.
deck = tray.find("Shape[@name='cargoDeck']")
slides = mapped_node("cargoSlides")
liner = scene.find(".//Shape[@name='cargoLiner']")
assert deck is not None and slides not in tray and liner not in tray
assert all(mesh.get("nonRenderable") != "true" for mesh in (deck, slides, rack, liner))
alloy, panel, mat_id, accent = deck.get("materialIds").split(",")
assert slides.get("materialIds").split(",") == [alloy, panel]
assert liner.get("materialIds").split(",") == [panel, alloy]
assert rack.get("materialIds").split(",") == [panel, alloy, mat_id, accent]
paint = vehicle.find("designColor2Configurations/material[@materialSlotName='daily17_stripePaint']")
assert model.find(f"Materials/Material[@name='{paint.get('materialSlotName')}']").get("materialId") == accent
for channel in ("Texture", "Normalmap"):
    maps = {model.find(f"Materials/Material[@materialId='{mid}']/{channel}").get("fileId")
            for mid in (panel, alloy, mat_id)}
    assert len(maps) == 1
    texture = model.find(f"Files/File[@fileId='{maps.pop()}']").get("filename")
    with Image.open(root / "objects/ivecoDaily" / texture) as atlas:
        assert atlas.format == "DDS" and atlas.size == (1024, 1024)

# The stowed tool and its leads hide together. The holder and all outlets
# must remain independent so the deployed tool can still draw its cables.
def check_parked_tool(kind, slot, *outlets):
    holder, = [h for h in vehicle.findall("handToolHolders/handToolHolder")
               if h.find(f"holder[@type='{kind}']") is not None]
    tool = ET.parse(root / holder.findtext("spawnedHandToolFilename"))
    assert tool.find("storable/holderType").get("type") == kind
    assert (root / tool.findtext("base/filename")).is_file()
    parked = mapped_node(f"dailyParked{slot}")
    socket = mapped_node(holder.find("holder").get("node"))
    assert socket.get("name") == f"dailyHolder{slot}"
    nodes = {socket, *(mapped_node(name) for name in outlets)}
    assert len(nodes) == 1 + len(outlets) and nodes.isdisjoint(parked.iter())
    mesh = parked.find(f"Shape[@name='dailyParked{slot}Mesh']")
    return set(mesh.get("materialIds").split(","))


def check_equipment_atlas(parts, prefix):
    for channel, suffix in (("Texture", "diffuse"), ("Normalmap", "normal")):
        maps = {model.find(f"Materials/Material[@materialId='{mid}']/{channel}").get("fileId")
                for mid in parts}
        assert len(maps) == 1
        texture = model.find(f"Files/File[@fileId='{maps.pop()}']").get("filename")
        assert texture == f"textures/{prefix}_{suffix}.dds"
        path = root / "objects/ivecoDaily" / texture
        with Image.open(path) as atlas:
            assert atlas.format == "DDS" and atlas.size == (1024, 1024)
        assert int.from_bytes(path.read_bytes()[28:32], "little") >= 9


def equipment_material(name):
    return model.find(f"Materials/Material[@name='{name}']").get("materialId")


equipment, fittings = [set(scene.find(f".//Shape[@name='{name}']").get("materialIds").split(","))
                       for name in ("WorkshopEquipment", "WorkshopEquipment_2")]
air_parts = check_parked_tool("ADSAIRGUN", 6, "skidHoseAirGun")
pressure = equipment_material("daily32_pressure")
assert pressure in equipment and air_parts & equipment & fittings
check_equipment_atlas(air_parts | {pressure}, "pressure32")

charge_parts = check_parked_tool("ADSCHARGERCABLES", 7, "skidCablesStart", "skidCablesStartNegative")
assert charge_parts == {equipment_material("dailyCharge" + name)
                        for name in ("Housing", "Cable", "Steel", "Copper")}
lens, panel = (equipment_material("dailyCharge" + name) for name in ("Lens", "Panel"))
assert lens in equipment and panel in fittings and not charge_parts & air_parts
check_equipment_atlas(charge_parts | {lens, panel}, "chargeKit")
# Positive and negative leads leave the two corresponding front sockets.
for anchor, z in (("skidCablesStart", -2.089), ("skidCablesStartNegative", -1.821)):
    outlet = mapped_node(anchor)
    assert tuple(map(float, outlet.get("translation").split())) == (-0.953, 1.935, z)
    assert tuple(map(float, outlet.get("rotation").split())) == (0, -90, 0)

# The Daily mounts the shared wall outlet sideways. Its cable must leave
# towards the open shutter, clear of the red clamp and the drawer stack.
power_outlet = mapped_node("dailyPowerOutlet")
assert power_outlet not in mapped_node("dailyParked7").iter()
assert tuple(map(float, power_outlet.get("rotation", "0 0 0").split())) == (0, 0, -90)
assert tuple(map(float, power_outlet.get("translation").split())) == (-0.932, 1.52, -2.3687)
shared_outlet = ET.parse(root / "objects/powerOutlets/wallOutletPlaceable.i3d")
plug_mount = shared_outlet.find(".//TransformGroup[@name='plugMount']")
assert power_outlet[0].get("translation") == plug_mount.get("translation")
assert power_outlet[1] == mapped_node("endPlug")

plates = {p.get("position"): mapped_node(p.get("node")) for p in vehicle.findall("licensePlates/licensePlate")}
assert set(plates) == {"FRONT", "BACK"}
seat = vehicle.find("enterable/passengerSeats/passengerSeat")
seat_node = mapped_node(seat.get("node"))
for child in [seat.get("exitPoint"), seat.find("camera").get("node"), seat.find("characterNode").get("node"),
              *(t.get("targetNode") for t in seat.findall("characterNode/target"))]:
    assert mapped_node(child) in list(seat_node)
joint = vehicle.find("attacherJoints/attacherJoint")
assert joint.get("jointType") == "trailerCar"
socket = vehicle.find("connectionHoses/target[@type='electric']")
assert socket.get("attacherJointIndices") == "1"
assert mapped_node(socket.get("node")) != mapped_node(joint.get("node"))
steering = {wheel.get("repr") for wheel in vehicle.findall(".//wheel/physics") if wheel.get("rotSpeed") == "1"}
assert set(vehicle.find("ai/agent").get("frontWheelNodes").split()) == steering and len(steering) == 2
bounds = vehicle.find("foliageBending/bendingNode")
for name in steering:
    x, _, z = map(float, mapped_node(name).get("translation").split())
    assert float(bounds.get("minX")) < x < float(bounds.get("maxX"))
    assert float(bounds.get("minZ")) < z < float(bounds.get("maxZ"))


for section, value, key in (
    ("lights", "turnLight", "indicatorLever"),
    ("drivable", "accelerationAxis", "pedalGas"),
    ("drivable", "decelerationAxis", "pedalBrake"),
    ("motorized", "movingDirection", "gearSelector"),
):
    binding = vehicle.find(f"{section}/dashboards/dashboard[@node='{key}']")
    assert binding.get("displayType") == "ROT" and binding.get("valueType") == value
    assert binding.get("minRot") != binding.get("maxRot")
    assert mapped_node(key).find("Shape") is not None
for pedal in ("Gas", "Brake"):
    target = vehicle.find(f"enterable/characterTargetNodeModifier[@node='playerRightFoot']/state[@node='foot{pedal}']")
    assert mapped_node("foot" + pedal) in list(mapped_node(target.get("referenceNode")))
for label in ("selectorPrint", "selectorPark"):
    assert mapped_node(label) in list(mapped_node("gearSelector"))

wiper = vehicle.find("wipers/wiper")
animation = vehicle.find(f"animations/animation[@name='{wiper.get('animName')}']")
assert animation.get("isKeyframe") == "true" and len(wiper.findall("state")) == 3
assert {sound.get("direction") for sound in animation.findall("sound")} == {"1", "-1"}
for part in animation.findall("part"):
    mapped_node(part.get("node"))
for side in ("Left", "Right"):
    sweep = animation.findall(f"part[@node='wiper{side}']")
    assert float(sweep[0].get("time")) == 0 and float(sweep[-1].get("time")) == 1
    assert sweep[0].get("rotation") != sweep[-1].get("rotation")
glass = mapped_node("CabExterior_glass")
window_id = glass.get("materialIds").split(",")[0]
for i in range(1, 7):
    assert mapped_node(f"wipeGlass{i}").get("materialIds") == window_id

# Door panes share the wipe zones' material. The atlas reserves a clear strip
# for their UVs so the windscreen's ceramic border cannot cover the side view.
window = model.find(f"Materials/Material[@materialId='{window_id}']")
assert window.get("alphaBlending") == "true" and window.get("customShaderVariation") == "vmaskUV2"
window_texture = window.find("Texture").get("fileId")
window_path = model.find(f"Files/File[@fileId='{window_texture}']").get("filename")
with Image.open(root / "objects/ivecoDaily" / window_path) as panes:
    alpha = panes.getchannel("A")
    w, h = alpha.size
    clear = alpha.crop((w // 5, h // 4, 4 * w // 5, 3 * h // 4)).getextrema()
    assert clear[0] == clear[1] and 0 < clear[0] < 32
    assert alpha.crop((0, 0, w * 36 // 1000, h)).getextrema() == clear
    assert alpha.getpixel((w // 2, h // 16)) > 224

# Decals must use the same second UV mask as the underlying painted panels.
# Switching the livery, guards or crane must not drop weathering from those parts.
assert vehicle.find("washable") is not None and vehicle.find("wearable") is not None
weather_map = model.find("Files/File[@filename='textures/daily_vmask.dds']")
exposure_map = model.find("Files/File[@filename='textures/dailyExposure.dds']")
weather_shader = model.find("Files/File[@filename='textures/dailyWeatherShader.xml']")
shader = ET.parse(root / "objects/ivecoDaily" / weather_shader.get("filename"))
assert shader.find("Parameters/Parameter[@name='scratches_dirt_snow_wetness']").get("type") == "float4"
assert shader.find("Variations/Variation[@name='vmaskUV2']") is not None
assert shader.find("Textures/Texture[@name='dailyExposure']").get("defaultColorProfile") == "linearRGB"
assert shader.find("UvUsages/UvUsage[@textureName='dailyExposure']").get("uvType") == "uv1"

for material in model.findall("Materials/Material"):
    slot = material.get("name")
    uses_weather = material.get("customShaderId") == weather_shader.get("fileId")
    assert uses_weather == (material.get("customShaderVariation") == "vmaskUV2"), slot
    exposure = material.find("Custommap[@name='dailyExposure']")
    if uses_weather:
        assert exposure is not None and exposure.get("fileId") == exposure_map.get("fileId"), slot
        assert material.find("Glossmap").get("fileId") == weather_map.get("fileId"), slot
        # The tyre detail must rotate with the tread without turning the body white underneath.
        packed = material.find("CustomParameter[@name='packedSnow']")
        if slot in ("daily17_tyreCrown", "daily17_tyreEdge", "daily17_sidewall", "daily17_rimPaint"):
            assert packed is not None and 0 < float(packed.get("value")) <= 1, slot
        else:
            assert packed is None, slot
    else:
        assert exposure is None, slot

for slot in ("daily17_cabPaint", "daily17_boxPaint", "daily17_rimPaint", "daily17_tyreCrown",
             "dailySideShutters", "dailyRearShutter", "dailyRearSill", "daily17_horizon",
             "dailyLiveryAccent", "dailyLiveryInk", "dailyLiverySafety", "dailyLiveryPanel",
             "dailyGuardPaint", "daily17_cranePaint", "daily17_windows"):
    material = model.find(f"Materials/Material[@name='{slot}']")
    assert material.get("customShaderVariation") == "vmaskUV2", slot

with Image.open(root / "objects/ivecoDaily" / weather_map.get("filename")) as atlas:
    # Cab trim samples the neutral corner at UV (0.999, 0.999). Keep its gutter
    # free of scratch and dirt values, including after block compression.
    w, h = atlas.size
    corner = atlas.crop((w - 12, 0, w, 12)).getextrema()
    assert corner[0][1] <= 3 and corner[2][1] <= 3
    scratch, occlusion, dirt = atlas.getextrema()[:3]
    assert scratch[1] > 140 and dirt[1] > 200 and occlusion[0] >= 240

# Both exposure channels need a dry gutter for the interior's constant UV.
exposure_path = root / "objects/ivecoDaily" / exposure_map.get("filename")
with exposure_path.open("rb") as stream:
    header = stream.read(148)
    assert header[84:88] == b"DX10" and int.from_bytes(header[128:132], "little") == 83  # BC5_UNORM
    assert int.from_bytes(header[28:32], "little") == 10
with Image.open(exposure_path) as atlas:
    assert atlas.size == (2048, 2048)
    assert atlas.crop((atlas.width - 6, 0, atlas.width, 6)).getextrema()[:2] == ((0, 0), (0, 0))
    assert all(lo == 0 and hi > 240 for lo, hi in atlas.getextrema()[:2])

holders = vehicle.findall("handToolHolders/handToolHolder/holder")
assert len(holders) == 9
for holder in holders:
    key = holder.get("node")
    node = mapped_node(key)
    assert node.get("visibility") == "false", key
    assert len(node) == 0, "Parked visuals must stay outside the hidden native holder"

# FS25 cycles front work lights before the service body here. High beam is
# a separate shortcut and can be the only active bit, even on a parked Daily.
lights = vehicle.find("lights")
states = [set(s.get("lightTypes").split()) for s in lights.findall("states/state")]
assert states == [{"0"}, {"0", "2"}, {"0", "1", "2"}]
# Adding a fifth type also shifts the brake/turn bits sent to implements.
assert all(set(n.get("lightTypes").split()) <= {"0", "1", "2", "3"} for n in lights.iter() if n.get("lightTypes"))
for name in ("taskFront", "taskStrip"):
    lamp = lights.find(f"defaultLights/defaultLight[@node='{name}']")
    assert lamp.get("lightTypes") == "1" and lamp.get("toggleVisibility") == "true"
work = mapped_node("skidWorkLights")
assert work.get("visibility") == "false"
assert {n.get("name") for n in work.findall("Light")} >= {f"dailyWork{side}" for side in ("Front", "Rear", "Left", "Right")}
assert set(lights.find("dashboards/dashboard[@node='ic25Work']").get("lightTypes").split()) == {"1", "2"}
fog = lights.find("defaultLights/defaultLight[@node='fogOptics']")
assert fog.get("lightTypes") == "2" and float(fog.get("intensity")) > 0
fog_material = mapped_node("fogOptics").get("materialIds")
assert model.find(f"Materials/Material[@materialId='{fog_material}']/CustomParameter[@name='lightControl']").get("value") == "0"
beam_materials = set()
for key, kind in (("lowBeamOptics", "0 3"), ("highBeamOptics", "3")):
    optic = lights.find(f"defaultLights/defaultLight[@node='{key}']")
    assert optic.get("lightTypes") == kind and not optic.get("excludedLightTypes")
    # glowShader multiplies emission by the texture alpha. A flat white fallback
    # lights up the whole reflector and loses the prismatic falloff.
    mid = mapped_node(key).get("materialIds")
    beam_materials.add(mid)
    material = model.find(f"Materials/Material[@materialId='{mid}']")
    assert material.get("customShaderVariation") == "staticLight"
    assert material.find("CustomParameter[@name='lightControl']").get("value") == "0"
    file_id = material.find("Texture").get("fileId")
    filename = model.find(f"Files/File[@fileId='{file_id}']").get("filename")
    with Image.open(root / "objects/ivecoDaily" / filename) as prisms:
        mask = prisms.getchannel("A")
        dim, bright = mask.getextrema()
        assert dim < 32 and bright > 224, key
        # The alpha cutout must leave a continuous core on both axes.
        width, height = mask.size
        core = mask.crop((width // 4, height // 4, width * 3 // 4, height * 3 // 4))
        assert core.getextrema()[0] > 128, key
assert len(beam_materials) == 2
for shape in scene.iter("Shape"):
    if shape.get("name") not in ("lowBeamOptics", "highBeamOptics"):
        assert beam_materials.isdisjoint(shape.get("materialIds", "").split(",")), shape.get("name")
# Two passive surfaces shared the bumper indicators' optical path. Only their
# palette cells may be cut out, on the cab alone, leaving the active lamps intact.
for part, slot, cell in (("CabExterior", 1, (11, 6)), ("CabExterior_2", 2, (10, 7))):
    panel = scene.find(f".//Shape[@name='{part}']")
    mid = panel.get("materialIds").split(",")[slot]
    material = model.find(f"Materials/Material[@materialId='{mid}']")
    assert material.get("customShaderVariation") == "vmaskUV2"
    assert all(mid not in n.get("materialIds", "").split(",") for n in scene.iter("Shape") if n is not panel)
    texture = material.find("Texture").get("fileId")
    filename = model.find(f"Files/File[@fileId='{texture}']").get("filename")
    with Image.open(root / "objects/ivecoDaily" / filename) as palette:
        scale = palette.width // 16
        transparent = {(x, y) for x in range(16) for y in range(16)
                       if palette.getpixel((x * scale + scale // 2, y * scale + scale // 2))[3] < 128}
        assert cell in transparent and transparent <= {(11, 6), (10, 7)}, part

for profile, quality in (("low", "Basic"), ("high", "Full")):
    for side in ("Left", "Right"):
        fog_key = f"fog{side}{quality}"
        assert lights.find(f"realLights/{profile}/light[@node='{fog_key}']").get("lightTypes") == "2"
        assert mapped_node(fog_key).tag == "Light"
        for beam, kind in (("FrontLight", "0 3"), ("HighBeam", "3")):
            key = f"daily{beam}{side}{quality}"
            lamp = lights.find(f"realLights/{profile}/light[@node='{key}']")
            assert lamp.get("lightTypes") == kind and not lamp.get("excludedLightTypes"), key
            assert mapped_node(key).tag == "Light"
            if profile == "high":
                assert lamp.get("iesProfile") == "$data/shared/ies/" + beam[0].lower() + beam[1:] + ".ies"

        # Both graphics settings need close, broad fog coverage and a narrow long beam.
        lamps = [mapped_node(name + side + quality) for name in ("fog", "dailyFrontLight", "dailyHighBeam")]
        fog_range, low_range, high_range = [float(node.get("range")) for node in lamps]
        fog_cone, low_cone, high_cone = [float(node.get("coneAngle")) for node in lamps]
        assert fog_range < low_range < high_range and fog_cone > low_cone > high_cone
        assert all(90 < float(node.get("rotation").split()[0]) < 180 for node in lamps)

# Direct shortcuts must also illuminate the tail and marker lights. FS25
# combines tail and stop inputs on the same dimmable mesh.
for name in ("rearBrakes", "tagLights", "markers", "roofClearance"):
    lamp = lights.find(f"defaultLights/defaultLight[@node='{name}']")
    assert set(lamp.get("lightTypes").split()) == {"0", "1", "2", "3"} and not lamp.get("excludedLightTypes")
# The Daily's mask listener addresses the first static brake lamp.
brake = lights.find("brakeLights/brakeLight")
assert brake.get("node") == "rearBrakes" and brake.get("toggleVisibility") != "true"
assert brake.get("intensity") == lights.find("defaultLights/defaultLight[@node='rearBrakes']").get("intensity")
reverse = {lamp.get("node") for lamp in lights.findall("reverseLights/reverseLight")}
assert reverse == {"reverseLeft", "reverseRight"}
for key in reverse | {"rearBrakes"}:
    mesh = mapped_node(key)
    mat = model.find(f"Materials/Material[@materialId='{mesh.get('materialIds')}']")
    assert mat.find("CustomParameter[@name='lightControl']").get("value") == "0"
    rgb = list(map(float, mat.find("CustomParameter[@name='emitColor']").get("value").split()))[:3]
    assert min(rgb) > 0.8 if key in reverse else rgb[0] > 0.8 and max(rgb[1:]) < 0.1
# The indicator and reverse lamp instance the same geometry. UV2 selects the amber
# light mask, while the reverse lamp and red lamps use the diffuse map's alpha.
for side in ("Left", "Right"):
    turn = mapped_node("signal" + side)
    backup = mapped_node("reverse" + side)
    for prefix in ("frontSignal", "mirrorSignal"):
        lamp = prefix + side
        assert lights.find(f".//turnLight{side}[@node='{lamp}']").get("uvSlotIndex") == "2"
        mid = mapped_node(lamp).get("materialIds")
        assert model.find(f"Materials/Material[@materialId='{mid}']/Custommap[@name='lightsIntensity']") is not None
    assert turn.get("shapeId") == backup.get("shapeId")
    assert turn.get("materialIds") != backup.get("materialIds")
    assert lights.find(f".//turnLight{side}[@node='signal{side}']").get("uvSlotIndex") == "2"
    turn_mat = model.find(f"Materials/Material[@materialId='{turn.get('materialIds')}']")
    assert turn_mat.find("Custommap[@name='lightsIntensity']") is not None
for lamp in ("rearBrakes", "runningRear", "reverseLeft", "reverseRight", "tagLights", "markers"):
    mid = mapped_node(lamp).get("materialIds")
    mat = model.find(f"Materials/Material[@materialId='{mid}']")
    assert mat.get("customShaderVariation") == "staticLight"
    assert mat.find("CustomParameter[@name='lightControl']").get("value") == "0"
    assert mat.find("CustomParameter[@name='baseColor']").get("value").split()[3] == "0"
    file_id = mat.find("Texture").get("fileId")
    filename = model.find(f"Files/File[@fileId='{file_id}']").get("filename")
    if lamp in ("markers", "rearBrakes"):
        # A hard cutout loses the marker rim and clips the red LEDs to dots.
        assert mat.get("alphaBlending") == "true"
    with Image.open(root / "objects/ivecoDaily" / filename) as lens:
        mask = lens.getchannel("A")
        lo, hi = mask.getextrema()
        assert lo < 64 and hi > 220
        if lamp == "rearBrakes":
            # The red LED occupies the first row of the third atlas column.
            cell = lens.height // 4
            row = mask.crop((2 * cell, 0, 3 * cell, cell))
            assert row.getpixel((cell // 2, cell // 2)) > 220
            assert row.getpixel((cell // 8, cell // 2)) < 32

# FS25 also writes zero to the inactive profile. Sharing a source between
# profiles can leave a lit lens with no spill, depending on iteration order.
signal_sources = set()
for profile in ("low", "high"):
    setup = lights.find(f"realLights/{profile}")
    for tag in ("turnLightLeft", "turnLightRight", "brakeLight", "reverseLight"):
        positions = []
        for lamp in setup.findall(tag):
            spot = mapped_node(lamp.get("node"))
            assert spot.tag == "Light" and spot.get("type") == "spot"
            assert spot not in signal_sources and lamp.get("hasShadows") == "false"
            signal_sources.add(spot)
            x, y, z = map(float, spot.get("translation").split())
            pitch, yaw, _ = map(float, spot.get("rotation").split())
            red, green, blue = map(float, spot.get("color").split())
            reach = float(spot.get("range"))
            assert float(spot.get("coneAngle")) >= 90
            if tag.startswith("turnLight"):
                assert (x > 0) == tag.endswith("Left") and x * yaw < 0
                assert red > green > blue and reach < 5
                positions.append("front" if z > 0 else "rear" if z < -5 else "mirror")
            else:
                assert z < -5 and -35 < pitch < 0
                positions.append("left" if x > 0.8 else "right" if x < -0.8 else "center")
                if tag == "reverseLight":
                    assert min(red, green, blue) > 0.8 * max(red, green, blue) and reach > 7
                    assert x * yaw > 0  # Toe in to overlap behind the hitch.
                else:
                    assert red > 8 * max(green, blue) and reach < 5
        if tag.startswith("turnLight"):
            assert sorted(positions) == (["front", "mirror", "rear"] if profile == "high" else ["front", "rear"])
        else:
            assert sorted(positions) == ["left", "right"]

skid = ET.parse(root / "objects/fieldServiceSkid/fieldServiceSkid.xml")
assert int(vehicle.findtext("storeData/price")) > int(skid.findtext("storeData/price"))

# FS adds the selected option in each group, even when it is the default.
# A crane swap replaces the complete package, including its outriggers.
cranes = vehicle.findall("design9Configurations/design9Configuration")
assert [item.get("saveId") for item in cranes] == ["standard", "none", "heavy"]
assert [item.get("saveId") for item in cranes if item.get("isDefault") == "true"] == ["standard"]
assert cranes[1].get("price") == "0"
stock_price = int(vehicle.findtext("storeData/price"))
for group in vehicle.iter():
    if not group.tag.endswith("Configurations") or group.tag == "design9Configurations":
        continue
    items = group.findall(group.tag[:-1])
    if items:
        selected = next((item for item in items if item.get("isDefault") == "true"), items[0])
        stock_price += int(selected.get("price", "0"))
assert {item.get("saveId"): stock_price + int(item.get("price")) for item in cranes} == {
    "none": 114900, "standard": 134900, "heavy": 157900,
}

config = vehicle.find("motorized/motorConfigurations/motorConfiguration")
motor = config.find("motor")
assert motor.get("maxForwardSpeed") == vehicle.findtext("storeData/specs/maxSpeed") == "90"
assert config.get("hp") == vehicle.findtext("storeData/specs/power") == "180"

# FS interpolates torque linearly. Peak power can lie BETWEEN two samples.
curve = [(float(k.get("rpm")), float(k.get("torque")) * float(motor.get("torqueScale")))
         for k in motor.findall("torque")]
assert curve[0][0] == float(motor.get("minRpm")) and curve[-1][0] == float(motor.get("maxRpm"))
assert max(torque for _, torque in curve) == dict(curve)[1600] == dict(curve)[2700] == 0.43
peaks = []
for (a, ta), (b, tb) in zip(curve, curve[1:]):
    assert b > a
    slope = (tb - ta) / (b - a)
    rpm = max(a, min(b, (a - ta / slope) / 2)) if slope < 0 else b
    peaks.append((rpm * (ta + slope * (rpm - a)) * math.pi / 30, rpm))
power, rpm = max(peaks)
assert rpm == 3500 and round(power) == 132 and round(power / 0.73549875) == 180

gearbox = config.find("transmission")
# FS25 registers both the numbered gear inputs and their neutral release
# only when manual gear selection is enabled, independently of L/H.
manual = gearbox.find("manualShift")
assert all(manual.get(key) == "true" for key in ("gears", "groups"))
assert float(gearbox.get("gearChangeTime")) > 0, "zero forces powershift without manual clutch"
ratios = [float(g.get("gearRatio")) for g in gearbox.findall("forwardGear")]
assert len(ratios) == 8 and all(a > b > 0 for a, b in zip(ratios, ratios[1:]))
groups = {g.get("name"): float(g.get("ratio")) for g in gearbox.findall("groups/group")}
assert gearbox.find('groups/group[@isDefault="true"]').get("name") == "H"
assert math.isclose(groups["H"] / groups["L"], 2.15 / 0.9, rel_tol=1e-5)
for wheel in vehicle.findall(".//wheel/physics"):
    assert math.isclose(float(wheel.get("radius")) * float(gearbox.get("axleRatio")), 5.13, rel_tol=1e-5)

units = vehicle.findall(".//fillUnits/fillUnit")
consumers = {c.get("fillType"): int(c.get("fillUnitIndex")) for c in vehicle.findall(".//consumer")}
assert consumers == {"diesel": 1, "def": 9}
for fuel, index in consumers.items():
    assert units[index - 1].get("fillTypes").lower() == fuel
skid = ET.parse(root / "objects/fieldServiceSkid/fieldServiceSkid.xml").findall(".//fillUnits/fillUnit")
assert len(skid) == 7
for tank, reference in zip(units[1:8], skid):
    assert tank.get("fillTypes") == reference.get("fillTypes")
    assert tank.get("updateMass") == "true"
for tank, reference in zip(units[1:6], skid[:5]):
    assert int(tank.get("capacity")) == 2 * int(reference.get("capacity"))
assert [tank.get("capacity") for tank in units[6:8]] == ["250", "120"]
assert units[0].get("capacity") == units[0].find('dashboard[@node="ic25Tank"]').get("maxValueSlider") == "90"
assert units[8].get("capacity") == "24"

# Steering and driveshaft meshes are children of visual pivots, independent
# of the physics wheels. The right CV joint is modelled on the opposite axis.
assert kind.find('specialization[@name="adsDailyChassis"]') is not None
motion = mapped_node("chassisMotion")
for side in ("L", "R"):
    for part in ("knuckle", "drive", "lower", "upper", "tie", "shock", "rearShock", "drop", "leafFront", "leafBack"):
        assert motion.find(f"./TransformGroup[@name='{part}{side}']//Shape") is not None
    mapped_node(f"wheelF{side}Repr")
    mapped_node(f"wheelR{side}")
spin = {}
for part in vehicle.findall("speedRotatingParts/speedRotatingPart"):
    wheels = part.get("wheelNodes").split()
    for name in wheels:
        mapped_node(name)
    for name in (part.get("nodes") or part.get("node")).split():
        assert mapped_node(name) in motion.iter() and mapped_node(name).find("Shape") is not None
        spin[name] = (float(part.get("wheelScale")), wheels)
for name in ("forwardPropSpin", "intermediatePropSpin", "aftPropSpin"):
    assert math.isclose(spin[name][0], float(gearbox.get("axleRatio")) * 0.43315, rel_tol=1e-5)
assert spin["aftPropSpin"] == spin["intermediatePropSpin"]
assert spin["driveLSpin"] == (1, ["wheelFLRepr"]) and spin["driveRSpin"] == (-1, ["wheelFRRepr"])
assert vehicle.find("suspensions/suspension[@useCharacterTorso='true']") is not None
hand = vehicle.find("enterable/characterTargetNodeModifier[@node='playerRightHand']/state")
lever = vehicle.find("motorized/gearLevers/gearLever")
assert hand.get("referenceNode") == lever.get("node") and hand.get("referenceNodeMovement") == "true"
assert mapped_node(hand.get("node")) in list(mapped_node("gearSelector"))
assert mapped_node(lever.get("node")) in list(mapped_node("gearSelector"))
positions = {int(state.get("gear")): state.get("xRot") for state in lever}
assert len({positions[-1], positions[0], positions[1]}) == 3
assert all(positions[gear] == positions[1] for gear in range(1, len(gearbox.findall("forwardGear")) + 1))
braking = vehicle.find("motorized/brakeForce")
assert float(braking.get("force")) == float(vehicle.find(".//motorConfiguration/motor").get("brakeForce"))
assert float(braking.get("maxForce")) > float(braking.get("force"))
assert braking.get("includeAttachables") == "false"

# Changing terrain profiles must not change axle geometry, painted rims or the
# saved default. Each choice switches exactly one tread on every drive node.
tire_configs = vehicle.findall("wheels/wheelConfigurations/wheelConfiguration")
profiles = [("DAILY_DEFAULT", "AT", "offRoad"), ("DAILY_ROAD", "HT", "street"), ("DAILY_MUD", "MT", "mud")]
assert len(tire_configs) == len(profiles)
stock = tire_configs[0].findall("wheels/wheel/physics")
assert len(stock) == 4
spare = mapped_node("spareWheel")
mount = mapped_node("spareMount")
assert spare in scene[0] and spare.get("visibility") == "false"
assert mount in spare and mapped_node("spareCarrier") in spare
spare_rim = mapped_node("spareRim")
assert spare_rim in mount
rim_slot = vehicle.find("rimColorConfigurations/material").get("materialSlotName")
rim_id = model.find(f"Materials/Material[@name='{rim_slot}']").get("materialId")
assert spare_rim.get("materialIds").split(",")[0] == rim_id
without_spare, underframe = vehicle.findall("design5Configurations/design5Configuration")
assert without_spare.get("isDefault") == "true" and without_spare.get("price") == "0"
assert underframe.get("price") == "750"
for option, active in [(without_spare, "false"), (underframe, "true")]:
    assert option.find("objectChange[@node='spareWheel']").get("visibilityActive") == active

# All finishes share the same plates and hardware. Switching directly
# between finishes must hide the previous instance as well.
protection = mapped_node("underbodyProtection")
assert protection in scene[0] and len(protection) == 3
assert len({part.get("shapeId") for part in protection}) == 1
slots = [part.get("materialIds").split(",") for part in protection]
assert len({ids[0] for ids in slots}) == 3 and all(ids[1:] == slots[0][1:] for ids in slots)
options = vehicle.findall("design6Configurations/design6Configuration")
assert [opt.get("saveId") for opt in options] == ["none", "aluminium", "anthracite", "black"]
assert options[0].get("isDefault") == "true" and options[0].get("price") == "0"
for index, option in enumerate(options):
    changes = {obj.get("node"): obj.get("visibilityActive") for obj in option.findall("objectChange")}
    assert changes == {part.get("name"): str(index == i).lower() for i, part in enumerate(protection, 1)}
    for name in changes:
        assert mapped_node(name).get("visibility") == "false"

# The original flaps stay on the service body. Both upgrades reuse the
# same extensions, but only Expedition should show the accent stripe.
flaps = vehicle.findall("design7Configurations/design7Configuration")
assert [item.get("saveId") for item in flaps] == ["standard", "heavyDuty", "expedition"]
assert flaps[0].get("isDefault") == "true" and flaps[0].get("price") == "0"
for item, visible in zip(flaps, [set(), {"flapExtensions", "flapADS"}, {"flapExtensions", "flapExpedition"}]):
    changes = {obj.get("node"): obj.get("visibilityActive") for obj in item.findall("objectChange")}
    assert set(changes) == {"flapExtensions", "flapADS", "flapExpedition"}
    assert changes == {key: str(key in visible).lower() for key in changes}
    for key in changes:
        assert mapped_node(key).get("visibility") == "false"
stripe = vehicle.find("designColor2Configurations/material").get("materialSlotName")
stripe_id = model.find(f"Materials/Material[@name='{stripe}']").get("materialId")
assert stripe_id in mapped_node("flapExpedition").get("materialIds").split(",")

# All five prints move with the slats. A style switch must also clear the
# original gradient and replace its painted slat faces with plain ones.
liveries = vehicle.findall("design8Configurations/design8Configuration")
assert [item.get("saveId") for item in liveries] == ["original", "clean", "technical", "safety"]
assert liveries[0].get("isDefault") == "true"
for index, option in enumerate(liveries, 1):
    states = {c.get("node"): c.get("visibilityActive") == "true" for c in option.findall("objectChange")}
    assert states["CabHorizon"] == (index == 1)
    if index == 1:
        assert all((mapped_node(key).get("visibility") != "false") == on for key, on in states.items())
    assert [k for k in states if k.startswith("liveryTrim") and states[k]] == [
        ("liveryTrimAccent", "liveryTrimClean", "liveryTrimAccent", "liveryTrimSafety")[index - 1]]
    for section in ("Air", "Charge", "Tools", "Weld", "Fluids"):
        slats = "Shutter" + section + "Slats"
        if section != "Fluids":
            assert states[slats + "Mesh"] == states[slats + "Horizon_glass"] == (index == 1)
            assert states["plain" + section] == (index != 1)
            assert mapped_node("plain" + section) in mapped_node(slats)
        for variant in (3, 4):
            name = f"livery{section}{variant}"
            assert mapped_node(name) in mapped_node(slats)
            assert states[name] == states[f"liveryCab{variant}"] == (index == variant)

# All styles must use the same shutter geometry and keep their grab points on the moving handles.
rear_grip = mapped_node("ShutterFluidsHandle").find("Shape").get("materialIds")
horizon_id = model.find("Materials/Material[@name='daily17_horizon']").get("materialId")
for section in ("Air", "Charge", "Tools", "Weld"):
    handle = mapped_node(f"Shutter{section}Handle")
    assert mapped_node(f"Shutter{section}Point") in handle
    assert handle.find("Shape").get("materialIds") == rear_grip
    original = mapped_node(f"Shutter{section}SlatsMesh")
    plain = mapped_node("plain" + section)
    assert original.get("shapeId") == plain.get("shapeId")
    paint_id, print_id = original.get("materialIds").split(",")
    assert paint_id != print_id and print_id == horizon_id
    assert plain.get("materialIds").split(",") == [paint_id, paint_id]

for slot in ("dailyLiveryAccent", "dailySafetyTrim"):
    assert vehicle.find(f"designColor2Configurations/material[@materialSlotName='{slot}']") is not None
    assert model.find(f"Materials/Material[@name='{slot}']") is not None
assert vehicle.find("designColor7Configurations") is None
assert vehicle.find("designColor8Configurations") is None
accent_id = model.find("Materials/Material[@name='dailyLiveryAccent']").get("materialId")
contrast_id = model.find("Materials/Material[@name='dailyLiverySafety']").get("materialId")
for section in ("Air", "Charge", "Tools", "Weld", "Cab", "Fluids"):
    ids = mapped_node(f"livery{section}4").get("materialIds").split(",")
    assert accent_id in ids and (contrast_id in ids) == (section == "Fluids")
assert (root / "objects/ivecoDaily/textures/livery_diffuse.dds").read_bytes()[:4] == b"DDS "

for config, (save_id, tread, physics_type) in zip(tire_configs, profiles):
    assert config.get("saveId") == save_id
    physics = config.findall("wheels/wheel/physics")
    assert len(physics) == 4
    for original, option in zip(stock, physics):
        assert option.attrib == dict(original.attrib, tireType=physics_type)
    changes = {obj.get("node"): obj.get("visibilityActive") for obj in config.findall("objectChange")}
    assert len(changes) == 15
    for pattern in ("AT", "HT", "MT"):
        name = "spareTread" + pattern
        shape = mapped_node(name)
        rear = mapped_node("tread" + pattern + "RL")
        assert shape in mount and shape.get("shapeId") == rear.get("shapeId")
        assert shape.get("materialIds") == rear.get("materialIds")
        assert changes[name] == str(pattern == tread).lower()
    for corner in ("FL", "FR", "RL", "RR"):
        drive = mapped_node("wheel" + corner)
        for pattern in ("AT", "HT", "MT"):
            name = "tread" + pattern + corner
            shape = mapped_node(name)
            assert shape in list(drive) and shape.get("materialIds") == "12,13"
            assert changes[name] == str(pattern == tread).lower()
            assert shape.get("visibility", "true") == str(pattern == "AT").lower()
for language in (root / "translations").glob("l10n_*.xml"):
    texts = ET.parse(language)
    for config in tire_configs:
        key = config.get("name").split("$l10n_")[1]
        assert texts.find(f".//text[@name='{key}']").get("text").strip(), (language, key)

# Preserve existing design indices while displaying Classic first after stock.
guards = ["guardExpedition", "guardHeavyDuty", "guardClassic"]
options = vehicle.findall("designConfigurations/designConfiguration")
assert [c.get("saveId") for c in options] == ["none", "expedition", "heavyDuty", "classic"]
sets = vehicle.findall("configurationSets/configurationSet")
assert len(sets) == len(options)
for group, index in zip(sets, [1, 4, 2, 3]):
    locked = {c.get("name"): int(c.get("index")) for c in group.findall("configuration")}
    assert group.get("name") == options[index - 1].get("name")
    assert locked == ({"design": 1, "designColor4": 1, "design2": 1} if index == 1 else {"design": index})
assert options[0].get("isDefault") == "true" and options[0].get("price") == "0"
for index, option in enumerate(options):
    states = {c.get("node"): c.get("visibilityActive") for c in option.findall("objectChange")}
    assert states.pop("guardLighting") == str(index != 0).lower()
    assert states == {name: str(i == index).lower() for i, name in enumerate(guards, 1)}

paint = vehicle.find("designColor4Configurations/material").get("materialSlotName")
assert paint not in {m.get("materialSlotName") for m in vehicle.findall("./*/material")
                     if m not in vehicle.findall("designColor4Configurations/material")}
accent = vehicle.find("designColor2Configurations/material").get("materialSlotName")
slots = {m.get("materialId"): m.get("name") for m in model.findall("Materials/Material")}
# The lettering and grille each span two cab meshes. Their finishes must
# stay separate from each other and the original shared metal materials.
for index, part in [(5, "Grille"), (6, "Emblem")]:
    tag = f"designColor{index}Configuration"
    finish = vehicle.find(tag + "s")
    chrome, black = finish.findall(tag)
    assert chrome.get("saveId") == "chrome" and chrome.get("isDefault") == "true"
    assert black.get("saveId") == "black" and black.get("color") != chrome.get("color")
    targets = {m.get("materialSlotName") for m in finish.findall("material")}
    assert targets == {f"daily{part}Edge", f"daily{part}Face"}
    for suffix, shape_name in [("Edge", "CabExterior"), ("Face", "CabExterior_2")]:
        target = f"daily{part}{suffix}"
        users = [s.get("name") for s in scene.iter("Shape")
                 if target in {slots.get(mid) for mid in s.get("materialIds", "").split(",")}]
        assert users == [shape_name]

for name in guards:
    shape = mapped_node(name)
    assert shape.get("visibility") == "false"
    materials = {slots[mid] for mid in shape.get("materialIds").split(",")}
    assert paint in materials
    assert (accent in materials) == (name != "guardClassic")

# The guard sets the mount, while the independent kit toggles whole groups.
# Real light sources and their visible optics must share the same parent.
mount = mapped_node("guardLighting")
assert mount.get("visibility") == "false"
groups = {node.get("name"): node for node in mount}
kits = vehicle.findall("design2Configurations/design2Configuration")
assert [k.get("saveId") for k in kits] == ["none", "spot", "linear", "professional"]
assert kits[0].get("isDefault") == "true" and kits[0].get("price") == "0"
for option in options[1:]:
    change = option.find("objectChange[@node='guardLighting']")
    assert len(change.get("translationActive").split()) == 3
    for kit, expected in zip(kits, [set(), {"guardSpots"}, {"guardLinear"}, {"guardSpots", "guardStrobes"}]):
        changes = {c.get("node"): c.get("visibilityActive") for c in kit.findall("objectChange")}
        assert changes.keys() == groups.keys()
        assert {k for k, v in changes.items() if v == "true"} == expected

for group, prefix, sides in [("guardSpots", "guardSpot", ("Left", "Right")), ("guardLinear", "guardBar", ("",))]:
    for side in sides:
        for suffix, kind in [("Halo", "0 2 3"), ("Beam", "3")]:
            key = prefix + suffix + side
            assert mapped_node(key) in groups[group]
            assert lights.find(f"defaultLights/defaultLight[@node='{key}']").get("lightTypes") == kind
    for profile, suffix in [("low", "Basic"), ("high", "Full")]:
        key = prefix + "Road" + suffix
        assert mapped_node(key) in groups[group] and mapped_node(key).tag == "Light"
        assert lights.find(f"realLights/{profile}/light[@node='{key}']").get("lightTypes") == "3"

# Roof lighting stays independent of the front guard and uses high beam only.
roof = {n.get("name"): n for n in mapped_node("roofLighting")}
roof_beam_materials = set()
roof_options = vehicle.findall("design3Configurations/design3Configuration")
assert [o.get("saveId") for o in roof_options] == ["none", "slim", "twin", "heavyDuty", "expedition"]
assert roof_options[0].get("isDefault") == "true" and roof_options[0].get("price") == "0"
for option, selected in zip(roof_options, [None, "roofSlim", "roofTwin", "roofHeavyDuty", "roofExpedition"]):
    states = {c.get("node"): c.get("visibilityActive") for c in option.findall("objectChange")}
    assert states == {key: str(key == selected).lower() for key in roof}
for key, group in roof.items():
    assert group.get("visibility") == "false" and mapped_node(key) is group
    optics = [n for n in group.findall("Shape") if "Beam" in n.get("name")]
    assert len(optics) == (4 if key == "roofExpedition" else 1)
    for optic in optics:
        name = optic.get("name")
        assert mapped_node(name) is optic
        roof_beam_materials.add(optic.get("materialIds"))
        assert lights.find(f"defaultLights/defaultLight[@node='{name}']").get("lightTypes") == "3"
    for profile, suffix in [("low", "Basic"), ("high", "Full")]:
        name = key + "Road" + suffix
        assert mapped_node(name) in group.findall("Light")
        assert lights.find(f"realLights/{profile}/light[@node='{name}']").get("lightTypes") == "3"
assert slots[mapped_node("roofHeavyDutyAccent").get("materialIds")] == accent

# The driving lamps and the amber flashers use different FS25 emission paths.
# Keep the roof optics independent from the white lamps on the front guard.
for mid in roof_beam_materials:
    material = model.find(f"Materials/Material[@materialId='{mid}']")
    assert material.get("customShaderVariation") == "staticLight"
    assert material.find("CustomParameter[@name='lightControl']").get("value") == "0"
    assert material.find("CustomParameter[@name='baseColor']").get("value").split()[3] == "0"
    file_id = material.find("Texture").get("fileId")
    filename = model.find(f"Files/File[@fileId='{file_id}']").get("filename")
    with Image.open(root / "objects/ivecoDaily" / filename) as optics_map:
        # The first cell holds the reflector and its bright focal point.
        side = optics_map.width // 4
        cup = optics_map.getchannel("A").crop((0, 0, side, side))
        assert cup.getpixel((side // 2, side // 2)) > 200
        assert cup.getpixel((side // 16, side // 2)) < 64
        # At a distance each roof LED must still have a visible face, not just
        # a single pinprick. The adjacent cell supplies the Expedition ring.
        assert sum(cup.histogram()[128:]) > side * side // 6
        assert optics_map.getpixel((side + side // 10, side // 2))[3] > 128
for shape in scene.iter("Shape"):
    if shape.get("name", "").startswith("guard"):
        assert roof_beam_materials.isdisjoint(shape.get("materialIds", "").split(","))

marker = lights.find("defaultLights/defaultLight[@node='roofClearance']")
assert marker.get("uvSlotIndex") == "2"
warning_nodes = {"roofClearance"}

# The visor and brackets toggle together, independently of all roof light kits.
visor = mapped_node("dailySunVisor")
assert visor in scene[0] and visor.get("visibility") == "false"
assert mapped_node("visorHardware") in visor and mapped_node("visorAcrylic") in visor
# The optional sun visor needs its own graded tint, independent of the wipe zones.
visor_id = mapped_node("visorAcrylic").get("materialIds")
visor_material = model.find(f"Materials/Material[@materialId='{visor_id}']")
assert visor_material.get("alphaBlending") == "true" and visor_id != window_id
visor_texture = visor_material.find("Texture").get("fileId")
visor_path = model.find(f"Files/File[@fileId='{visor_texture}']").get("filename")
with Image.open(root / "objects/ivecoDaily" / visor_path) as acrylic:
    tint = acrylic.getchannel("A")
    w, h = tint.size
    assert 0 < tint.getpixel((w // 2, 4 * h // 5)) < tint.getpixel((w // 2, h // 8)) < 255

visor_options = vehicle.findall("design4Configurations/design4Configuration")
assert [o.get("saveId") for o in visor_options] == ["none", "smoked"]
assert visor_options[0].get("isDefault") == "true"
for option, active in zip(visor_options, ["false", "true"]):
    assert [(c.get("node"), c.get("visibilityActive")) for c in option.findall("objectChange")] == [
        ("dailySunVisor", active)
    ]

# The tread ribs share one two-sided surface where the original faces coincided.
entry = scene.find(".//Shape[@name='CabExterior_2']")
assert entry.get("doubleSided") == "true"
trim = model.find("Materials/Material[@name='dailyEntryTrim']")
assert trim.get("materialId") in entry.get("materialIds").split(",")
assert trim.find("Texture").get("fileId") != trim.find("Normalmap").get("fileId")

# FS registers the selected roof pair and both shared pairs. Guard strobes
# inherit visibility and placement from the installed guard and light kit.
options = lights.findall("beaconLightConfigurations/beaconLightConfiguration")
assert [(o.get("saveId"), o.get("price")) for o in options] == [
    ("classic", "0"), ("standard", "500"), ("professional", "1250")]
assert [o.get("saveId") for o in options if o.get("isDefault") == "true"] == ["standard"]
shared_beacons = lights.findall("beaconLights/beaconLight")
assert len(shared_beacons) == 4


def check_beacon_pair(entries, source, optic, pulses):
    # BeaconLight.update drives the real light from the first static light.
    # Both sides must repeat on the same clock, with a dark gap between bursts.
    for side in ("Left", "Right"):
        beacon, = [e for e in entries if e.get("realLight") == source + side]
        lamp, = beacon.findall("staticLight")
        assert lamp.get("node") == optic + side and float(lamp.get("intensity")) > 0
        node, lens = mapped_node(source + side), mapped_node(optic + side)
        assert node.tag == "Light" and node.get("visibility") == "false"
        mid = lens.get("materialIds")
        assert model.find(f"Materials/Material[@materialId='{mid}']").get("customShaderVariation") == "staticLight"
        assert lamp.get("multiBlink") == "true"
        count, pause, frequency, phase = map(float, lamp.get("multiBlinkParameters").split())
        assert count == pulses and pause > count
        assert math.isclose(frequency / (count + pause), 7)
        offset = 0 if side == "Left" else math.pi * (count + pause)
        assert math.isclose(phase, offset, abs_tol=1e-6)
        if source == "dailyFlashGuard":
            assert node in groups["guardStrobes"] and lens in groups["guardStrobes"]
            lamp_x, lamp_y, lamp_z = map(float, node.get("translation").split())
            x, y, z = map(float, lens.get("translation").split())
            assert (lamp_x, lamp_y) == (x, y) and z < lamp_z < z + 0.1
        else:
            warning_nodes.add(optic + side)


check_beacon_pair(shared_beacons, "dailyFlashRear", "roofBeaconRear", 2)
check_beacon_pair(shared_beacons, "dailyFlashGuard", "guardFlashLens", 2)
flashes = {"Classic": 1, "Standard": 2, "Professional": 3}
states = {}
for opt in options:
    style = opt.get("saveId").capitalize()
    prefix = "roofBeaconBar" if style == "Standard" else "beacon" + style
    expected = {"beacon" + style + suffix for suffix in ("Case", "Lens")}
    expected.update(prefix + side for side in ("Left", "Right"))
    changes = {c.get("node"): c.get("visibilityActive") == "true" for c in opt.findall("objectChange")}
    assert len(changes) == 12 and (not states or changes.keys() == states.keys())
    states.update(changes)
    assert {key for key, active in states.items() if active} == expected
    for key, active in states.items():
        shape = mapped_node(key)
        if style == "Standard":
            assert active == (shape.get("visibility") != "false")
    assert len(opt.findall("beaconLight")) == 2
    check_beacon_pair(opt.findall("beaconLight"), "dailyFlashBar", prefix, flashes[style])

# Only the Standard bar has emitters that overlap the curved ends of its cover.
bar = mapped_node("roofBeaconBarLeft").get("materialIds")
assert mapped_node("roofBeaconBarRight").get("materialIds") == bar
assert model.find(f"Materials/Material[@materialId='{bar}']").get("alphaBlending") == "true"
assert all(mapped_node(key).get("materialIds") != bar for key in warning_nodes if not key.startswith("roofBeaconBar"))
warning_maps = set()
for key in warning_nodes:
    mid = mapped_node(key).get("materialIds")
    material = model.find(f"Materials/Material[@materialId='{mid}']")
    intensity = material.find("Custommap[@name='lightsIntensity']").get("fileId")
    assert intensity != material.find("Texture").get("fileId")
    warning_maps.add(intensity)
for file_id in warning_maps:
    filename = model.find(f"Files/File[@fileId='{file_id}']").get("filename")
    with Image.open(root / "objects/ivecoDaily" / filename) as mask:
        red, green, blue = mask.getextrema()[:3]
        assert red[0] < 64 and red[1] > 220 and blue[1] < green[1] < red[1]

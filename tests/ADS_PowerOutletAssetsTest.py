"""Verify wall-mounted heaters, thermometers and electricity meters, and the outlet lid/plug/cable hierarchy."""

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

heater = desc.find("placeableTypes/type[@name='adsWallHeater']")
assert heater.get("parent") == "placeable"
assert [node.get("name") for node in heater] == ["placement", "adsWallMount", "adsRoomHeater"]
heater_spec = desc.find("placeableSpecializations/specialization[@name='adsRoomHeater']")
assert heater_spec.get("className") == "ADS_WallHeater" and (ROOT / heater_spec.get("filename")).is_file()
keys.update({"ads_roomHeater_turnOn", "ads_roomHeater_turnOff", "ads_room_heating", "ads_room_cooling",
             "ads_room_limit", "ads_room_stable", "ads_room_rate", "ads_room_hour"})
for key in ("roomHeaterOn", "roomHeaterOff"):
    sound = sounds.find(key)
    assert sound.get("linkNode") == "0" and (ROOT / sound.get("file")).read_bytes()[:4] == b"OggS"
assert sounds.find("instrumentButton").get("file") == sounds.find("roomHeaterOn").get("file")
assert sounds.find("em100DoorOpen").get("file") != sounds.find("em100DoorClose").get("file")
for key in ("instrumentButton", "em100DoorOpen", "em100DoorClose"):
    sound = sounds.find(key)
    assert sound.get("linkNode") == "0" and sound.get("loops") == "1"
    data = (ROOT / sound.get("file")).read_bytes()
    assert data.startswith(b"OggS") and data.split(b"\x01vorbis", 1)[1][4] == 1, f"Expected mono Vorbis for {key}"

mount = desc.find("placeableSpecializations/specialization[@name='adsWallMount']")
assert (ROOT / mount.get("filename")).is_file()
keys.add("ads_wallMount_wallPlacementRequired")

meter = desc.find("placeableTypes/type[@name='adsThermometer']")
assert meter.get("parent") == "placeable"
assert [node.get("name") for node in meter] == ["placement", "adsWallMount", "adsThermometer"]
meter_spec = desc.find("placeableSpecializations/specialization[@name='adsThermometer']")
assert meter_spec.get("className") == "ADS_Thermometer" and (ROOT / meter_spec.get("filename")).is_file()
keys.update({"ads_thermometer_reset", "ads_thermometer_mount", "ads_thermometer_aim", "ads_thermometer_cancel"})
keys.update({"ads_installation_box_permission", "ads_installation_box_blocked"})
electric = desc.find("placeableTypes/type[@name='adsElectricityMeter']")
assert [node.get("name") for node in electric] == ["placement", "adsWallMount", "adsElectricityMeter"]
electric_spec = desc.find("placeableSpecializations/specialization[@name='adsElectricityMeter']")
assert electric_spec.get("className") == "ADS_ElectricityMeter" and (ROOT / electric_spec.get("filename")).is_file()
keys.update("ads_em100_" + k for k in ("name", "function", "purpose", "mount", "aim", "cancel", "open", "close", "menu", "reset"))
glyphs = set()
for control in ("Mount", "Open", "Close", "Menu", "Reset"):
    data = (ROOT / f"images/icons/service/portableEquipment/em100{control}.dds").read_bytes()
    assert data[:4] == b"DDS " and data[84:88] == b"DXT5" and len(data) == 128 + 128 * 128
    glyphs.add(data)
assert len(glyphs) == 5
for box_name in ("adsThermometerBox", "adsOutletBox", "adsElectricityMeterBox"):
    box_type = desc.find(f"vehicleTypes/type[@name='{box_name}']")
    assert box_type.get("parent") == "pallet" and box_type.find("specialization").get("name") == "adsInstallationBox"
box_spec = desc.find("specializations/specialization[@name='adsInstallationBox']")
assert box_spec.get("className") == "ADS_InstallationBox" and (ROOT / box_spec.get("filename")).is_file()
keys.update("ads_outlet_" + key for key in ("socket_count", "mount_wall", "mount_post", "aim_wall", "aim_post",
                                           "wall_function", "post_function", "cancel"))
thermometers = {"t10": ("column",), "t20m": ("display", "reset", "label")}
heaters = {"w03": (350, "2.2"), "w15": (1250, "2.6"), "w60": (3900, "3.0")}
outlets = ("wallOutlet", "wallOutlet3", "wallOutlet5", "powerPost", "powerPost3", "powerPost5")
for model in (*outlets, *heaters, *thermometers, "em100"):
    is_heater = model in heaters
    is_meter = model in thermometers or model == "em100"
    if is_meter:
        folder, item_type = ("electricityMeter", "adsElectricityMeter") if model == "em100" else ("thermometers", "adsThermometer")
    else:
        folder, item_type = ("roomHeaters", "adsWallHeater") if is_heater else ("powerOutlets", "adsPowerOutlet")
    path = f"objects/{folder}/{model}.xml"
    assert registered.count(path) == 1
    item = ET.parse(ROOT / path).getroot()
    assert item.get("type") == item_type
    store = item.find("storeData")
    assert store.findtext("species") == "PLACEABLE"
    assert store.findtext("showInStore", "true") == ("false" if is_meter else "true"), model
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
    if is_meter:
        # Existing saves still resolve the mounted model. Only its box is for sale.
        packed = f"objects/{folder}/{model}Box.xml"
        assert registered.count(packed) == 1
        box = ET.parse(ROOT / packed).getroot()
        assert box.get("type") == item_type + "Box"
        assert box.findtext("storeData/showInStore", "true") == "true"
        for field in ("name", "price", "image"):
            assert box.findtext("storeData/" + field) == store.findtext(field)
        assert box.findtext("base/supportsPickUp") == "true" and box.findtext("storeData/allowLeasing") == "false"
        box_path = ROOT / box.findtext("base/filename")
        cart = ET.parse(box_path)
        assert (box_path.parent / cart.find("Shapes").get("externalShapesFile")).is_file()
        for file in cart.findall("Files/File"):
            assert (box_path.parent / file.get("filename")).is_file()
        assert cart.find("Scene")[0].get("dynamic") == "true"
        assert box.find("installationBox").get("model") == model
        assert resolve(cart.find("Scene"), box.find("installationBox").get("mountPoint")).get("name") == "mountPoint"
        belt = box.find("tensionBeltObject/meshNodes/meshNode")
        assert resolve(cart.find("Scene"), belt.get("node")).get("name") == "beltBox"
        preview = ET.parse(filename.with_name(model + "Ghost.i3d"))
        assert preview.find("Shapes").get("externalShapesFile") == i3d.find("Shapes").get("externalShapesFile")
        assert [node.get("name") for node in preview.find("Scene")] == ["free", "blocked"]
        assert all("static" not in n.attrib and "dynamic" not in n.attrib for n in preview.find("Scene").iter())
        assert item.find("wallMount").get("snapHeight") == "1.55"
        assert filename.name == model + ".i3d"
        assert store.findtext("image") == f"images/pictures/store/{model}.dds"
        if model == "em100":
            assert box.findtext("storeData/functions/function") == "$l10n_ads_em100_function"
            assert store.findtext("functions/function") == "$l10n_ads_em100_purpose"
            colors = [(c.get("saveId"), c.get("color")) for c in item.findall("colorConfigurations/colorConfiguration")]
            assert len(colors) == 14 and colors == [(c.get("saveId"), c.get("color"))
                for c in box.findall("baseColorConfigurations/baseColorConfiguration")]
            mappings = {m.get("id"): m.get("node") for m in item.findall("i3dMappings/i3dMapping")}
            cfg = item.find("electricityMeter")
            for name in ("doorPivot", "latchPivot", "menuButton", "resetButton", "display"):
                assert resolve(scene, mappings[cfg.get(name)]).get("name") == name
            display = resolve(scene, mappings[cfg.get("display")])
            assert all(n.get("shapeId") != display.get("shapeId") for n in preview.find("Scene").iter("Shape"))
            material = i3d.find(f"Materials/Material[@materialId='{display.get('materialIds')}']")
            shader = i3d.find(f"Files/File[@fileId='{material.get('customShaderId')}']")
            params = ET.parse(filename.parent / shader.get("filename")).findall("Parameters/Parameter")
            assert {p.get("name") for p in params} == {"upperDigitsA", "upperDigitsB", "lowerDigitsA", "lowerDigitsB",
                                                       "lcdState", "showEuro"}
            continue
        assert box.findtext("storeData/functions/function") == store.findtext("functions/function")
        for node in preview.find("Scene"):
            assert node.get("shapeId") == scene[0].find("Shape[@name='thermometer']").get("shapeId")
        cfg = item.find("thermometer")
        maps = ("Texture", "Specular") if model == "t20m" else ()
        textures = {unit + kind for kind in maps for unit in ("celsius", "fahrenheit")}
        assert set(cfg.attrib) == set(thermometers[model]) | textures
        for field in thermometers[model]:
            assert resolve(scene, cfg.get(field)).get("name") == ("thermometer" if field == "label" else field)
        for kind in maps:
            pair = [(ROOT / cfg.get(unit + kind)).read_bytes() for unit in ("celsius", "fahrenheit")]
            assert pair[0][:148] == pair[1][:148] and len(pair[0]) == len(pair[1]) and pair[0] != pair[1]
        if model == "t20m":
            material = resolve(scene, cfg.get("display")).get("materialIds")
            shader = i3d.find(f"Materials/Material[@materialId='{material}']").get("customShaderId")
            path = i3d.find(f"Files/File[@fileId='{shader}']").get("filename")
            params = ET.parse(filename.parent / path).findall("Parameters/Parameter")
            assert {p.get("name") for p in params} == {"currentDigits", "minimumDigits", "maximumDigits"}
            assert all(p.get("type") == "float4" for p in params)
        continue
    if is_heater:
        price, snap_height = heaters[model]
        assert item.find("wallMount").get("snapHeight") == snap_height
        assert int(store.findtext("price")) == price and store.findtext("canBeSold") == "true"
        assert store.findtext("image") == f"images/pictures/store/{model}.dds"
        assert item.findtext("base/filename") == f"objects/roomHeaters/{model}.i3d"
        unit = item.find("roomHeater")
        assert int(unit.get("powerKW")) == int(model[1:])
        size = {"w03": "Small", "w15": "Medium", "w60": "Large"}[model]
        assert unit.get("soundId") == f"tool.roomHeater.{size.lower()}"
        blower = sounds.find(f"roomHeater{size}Blower")
        assert blower.get("loops") == "0" and 0 < float(blower.get("fadeIn")) < 1
        assert blower.get("file") == f"sounds/workshopEquipment/roomHeater{size}Blower.ogg"
        data = (ROOT / blower.get("file")).read_bytes()
        assert data.startswith(b"OggS") and data.split(b"\x01vorbis", 1)[1][4] == 1, "Expected mono Vorbis"
        control = {"w03": "powerSwitch", "w15": "heaterControl", "w60": "thermostat"}[model]
        assert resolve(scene, unit.get("control")).get("name") == control
        assert resolve(scene, unit.get("fan")).get("name") == ("impellerLeft" if model == "w60" else "impeller")
        if model == "w60":
            assert resolve(scene, unit.get("secondFan")).get("name") == "impellerRight"
        assert any(shape.get("static") == "true" and shape.get("nonRenderable") == "true"
                   and int(shape.get("collisionFilterGroup"), 0) & 0x1000 for shape in scene.iter("Shape")), model
        continue
    count = int(model[-1]) if model[-1].isdigit() else 1
    wall = model.startswith("wallOutlet")
    family = "wallOutlet" if wall else "powerPost"
    box_path = f"objects/powerOutlets/{family}Box.xml"
    assert registered.count(box_path) == 1
    box = ET.parse(ROOT / box_path).getroot()
    assert box.get("type") == "adsOutletBox" and box.findtext("storeData/showInStore", "true") == "true"
    assert box.findtext("base/supportsPickUp") == "true" and box.findtext("storeData/allowLeasing") == "false"
    assert box.findtext("storeData/image") == f"images/pictures/store/{family}.dds"
    assert box.findtext("storeData/functions/function") == store.findtext("functions/function")
    assert box.find("installationBox").get("model") == family
    packed_path = ROOT / box.findtext("base/filename")
    packed = ET.parse(packed_path)
    assert (packed_path.parent / packed.find("Shapes").get("externalShapesFile")).is_file()
    for file in packed.findall("Files/File"):
        assert (packed_path.parent / file.get("filename")).is_file()
    assert packed.find("Scene")[0].get("dynamic") == "true"
    assert resolve(packed.find("Scene"), box.find("installationBox").get("mountPoint")).get("name") == "mountPoint"
    assert resolve(packed.find("Scene"), box.find("tensionBeltObject/meshNodes/meshNode").get("node")).get("name") == "beltBox"
    choices = box.find("designConfigurations")
    assert choices.get("title") == "$l10n_ads_outlet_socket_count"
    assert [int(opt.get("name")) for opt in choices] == [1, 3, 5]
    assert [opt.get("saveId") for opt in choices] == ["sockets1", "sockets3", "sockets5"]
    option = choices[count // 2]
    assert int(box.findtext("storeData/price")) + int(option.get("price")) == int(store.findtext("price"))
    switch = option.find("objectChange")
    assert switch.get("visibilityActive") == "true" and switch.get("visibilityInactive") == "false"
    skin = resolve(packed.find("Scene"), switch.get("node"))
    assert skin.get("name") == f"box{count}" and (skin.get("visibility", "true") == "true") == (count == 1)
    if wall:
        # All cartons have the same packing allowance around the 76 mm socket pitch.
        base_width = float(box.find("base/size").get("width"))
        size = option.find("size")
        width = base_width if size is None else float(size.get("width"))
        assert abs(width - (0.176 + (count - 1) * 0.076)) < 1e-6
        belt = option.find("objectChange[@scaleActive]")
        assert belt.get("node") == box.find("tensionBeltObject/meshNodes/meshNode").get("node")
        sx, sy, sz = map(float, belt.get("scaleActive").split())
        assert abs(sx * base_width - width) < 1e-6 and sy == sz == 1
        edges = option.findall("objectChange[@compoundChildActive='true']")
        assert len(edges) == (0 if count == 1 else 2)
        for change, sign in zip(edges, (-1, 1)):
            edge = resolve(packed.find("Scene"), change.get("node"))
            assert change.get("compoundChildInactive") == "false" and edge.get("compoundChild") == "true"
            assert abs(float(edge.get("translation").split()[0]) - sign * (width + base_width) / 4) < 1e-6
    preview = ET.parse(filename.with_name(model + "Ghost.i3d"))
    assert preview.find("Shapes").get("externalShapesFile") == i3d.find("Shapes").get("externalShapesFile")
    assert [n.get("name") for n in preview.find("Scene")] == ["free", "blocked"]
    assert not any(n.get("static") or n.get("dynamic") for n in preview.find("Scene").iter())
    assert store.findtext("image") == f"images/pictures/store/{model}.dds"
    assert int(store.findtext("price")) > 0 and filename.name == model + "Placeable.i3d"
    nodes = {entry.get("id"): resolve(scene, entry.get("node")) for entry in item.find("i3dMappings")}
    outlet = item.find("powerOutlet")
    assert (outlet.get("wallMounted") == "true") == wall
    sockets = outlet.findall("socket") or [outlet]
    assert len(sockets) == count
    assert len(set(nodes.values())) == len(nodes) == len(item.find("i3dMappings"))
    for i, socket in enumerate(sockets, 1):
        mount, lid, plug, start, end, tail = (nodes[socket.get(name)] for name in
            ("plugMount", "lid", "plug", "cableAttach", "endPlug", "endCableAttach"))
        suffix = f"{i:02}" if count > 1 else ""
        assert mount.get("name") == "plugMount" + suffix and lid.get("name") == "outletLid" + suffix
        assert lid.find(f"Shape[@name='cover{suffix}']") is not None
        assert plug in mount and start in plug and tail in end and plug is not end
        if count == 1:
            assert nodes[click.get("linkNode")] is end
            assert start.get("name") == tail.get("name") == "cableAttach"
        else:
            group = scene.find(f".//TransformGroup[@name='socket{suffix}']")
            assert mount in group and lid in group and end in group
            assert start.get("name") == f"plug{suffix}_cableAttach"
            assert tail.get("name") == f"endPlug{suffix}_cableAttach"
        assert plug.get("visibility") == end.get("visibility") == "false"
        face = plug.find("TransformGroup[@name='plugFace']" if count == 1 else
                         f"TransformGroup[@name='plug{suffix}_plugFace']")
        assert all(abs(float(a) + float(b)) < 1e-6 for a, b in
                   zip(plug.get("translation").split(), face.get("translation").split()))
    assert any(node.get("static") == "true" for node in scene.iter("Shape")), model
    boxes = item.findall("placement/testAreas/testArea")
    assert len(boxes) == (0 if wall else 1)
    for box in boxes:
        assert nodes[box.get("endNode")] in nodes[box.get("startNode")]

# The mains cords of the appliances: nodes found by name, textures present.
for model in ("mobileCharger/mobileCharger.i3d", "mobileCharger/bs140.i3d", "airCompressor/airCompressor.i3d",
              "oilDispenser/oilDispenser.i3d", "oilDrainCart/oilDrainCart.i3d"):
    appliance = ROOT / "objects" / model
    i3d = ET.parse(appliance)
    for file in i3d.findall("Files/File"):
        path = file.get("filename")
        assert path.startswith("$data") or (appliance.parent / path).is_file(), path
    nodes = {node.get("name"): node for node in i3d.find("Scene").iter()}
    assert {"mainsCordStored", "mainsPlugPoint", "mainsCableOutlet"} <= nodes.keys(), model
    if appliance.stem in ("mobileCharger", "airCompressor"):
        trigger = nodes["playerTrigger"]
        x, _, z = map(float, trigger.get("translation").split())
        sx, _, sz = map(float, trigger.get("scale").split())
        # Native holder triggers must reach both handles and the opposite face.
        hx, hz = (0.90, 1.20) if appliance.stem == "mobileCharger" else (0.42, 0.60)
        assert min(hx*sx - abs(x), hz*sz - abs(z)) >= 1.19, model
    if appliance.stem == "bs140":
        assert {"ammeterNeedle", "cablesNode", "collisionPlugHolder", "playerTrigger"} <= nodes.keys()
        assert [node.get("name") for node in nodes["mainsCordStored"]] == ["mainsCord", "powerPlug"]
    else:
        assert "mainsCordHolder" in nodes
        assert [node.get("name") for node in nodes["mainsCordStored"]] == ["mainsCoil", "mainsPlug"]
    ids = [node.get("nodeId") for node in i3d.find("Scene").iter() if node.get("nodeId")]
    assert len(ids) == len(set(ids))
types = {row.get("name"): [spec.get("name") for spec in row.findall("specialization")]
         for row in ET.parse(ROOT / "modDesc.xml").iter("type")}
assert "adsMainsCord" in types["adsPushableMobileCharger"] and "adsMainsCord" in types["adsPushableAirCompressor"]
assert {"adsMainsCord", "adsMobileCharger", "handToolHolders"} <= set(types["adsPortableCharger"])
keys.add("ads_chargerMains_required")
keys |= {"ads_mainsCord_" + action for action in ("take", "store", "plug", "unplug")}
keys |= {"ads_chargerMains_empty", "ads_airCompressor_noPower", "ads_air_compressor_function", "ads_oil_drain_cart_function"}
keys |= {option + "_" + part for option in ("ads_mobileChargerBattery", "ads_equipmentPower") for part in ("label", "tooltip")}
assert (ROOT / "images/icons/service/powerPlug.dds").read_bytes()[:4] == b"DDS "
locales = list((ROOT / "translations").glob("l10n_*.xml"))
assert len(locales) == 16
for filename in locales:
    texts = ET.parse(filename).find("texts")
    for key in keys:
        rows = texts.findall(f"text[@name='{key}']")
        assert len(rows) == 1 and rows[0].get("text"), (filename, key)

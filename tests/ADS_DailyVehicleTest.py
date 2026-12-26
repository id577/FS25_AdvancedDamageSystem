"""Verify the Daily's store preview and figures against the FS25 vehicle configuration."""
import math
from pathlib import Path
import xml.etree.ElementTree as ET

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
assert mapped_node("dailyPowerOutlet")[1] == mapped_node("endPlug")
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
for i in range(1, 7):
    assert mapped_node(f"wipeGlass{i}").get("materialIds") == glass.get("materialIds").split(",")[0]

holders = vehicle.findall("handToolHolders/handToolHolder/holder")
assert len(holders) == 9
for holder in holders:
    key = holder.get("node")
    node = mapped_node(key)
    assert node.get("visibility") == "false", key
    assert len(node) == 0, "Parked visuals must stay outside the hidden native holder"

# FS25 combines tail and stop inputs on one dimmable mesh. Reversing
# needs visible white LEDs as well as a road light for each graphics profile.
lights = vehicle.find("lights")
assert any(set(s.get("lightTypes").split()) == {"0", "2"} for s in lights.findall("states/state"))
fog = lights.find("defaultLights/defaultLight[@node='fogOptics']")
assert fog.get("lightTypes") == "2" and float(fog.get("intensity")) > 0
fog_material = mapped_node("fogOptics").get("materialIds")
assert model.find(f"Materials/Material[@materialId='{fog_material}']/CustomParameter[@name='lightControl']").get("value") == "0"
high_state = next(s for s in lights.findall("states/state") if "3" in s.get("lightTypes").split())
assert "0" in high_state.get("lightTypes").split()
for key, kind in (("lowBeamOptics", "0"), ("highBeamOptics", "3")):
    optic = lights.find(f"defaultLights/defaultLight[@node='{key}']")
    assert optic.get("lightTypes") == kind and not optic.get("excludedLightTypes")
for profile, quality in (("low", "Basic"), ("high", "Full")):
    for side in ("Left", "Right"):
        fog_key = f"fog{side}{quality}"
        assert lights.find(f"realLights/{profile}/light[@node='{fog_key}']").get("lightTypes") == "2"
        assert mapped_node(fog_key).tag == "Light"
        for beam, kind in (("FrontLight", "0"), ("HighBeam", "3")):
            key = f"daily{beam}{side}{quality}"
            lamp = lights.find(f"realLights/{profile}/light[@node='{key}']")
            assert lamp.get("lightTypes") == kind and not lamp.get("excludedLightTypes"), key
            assert mapped_node(key).tag == "Light"

tail = lights.find("defaultLights/defaultLight[@node='rearBrakes']")
assert tail.get("lightTypes") == "0"
assert all("0" in state.get("lightTypes").split() for state in lights.findall("states/state"))
assert lights.find("brakeLights/brakeLight[@node='rearBrakes']").get("toggleVisibility") != "true"
reverse = {lamp.get("node") for lamp in lights.findall("reverseLights/reverseLight")}
assert reverse == {"reverseLeft", "reverseRight"}
for key in reverse | {"rearBrakes"}:
    mesh = mapped_node(key)
    mat = model.find(f"Materials/Material[@materialId='{mesh.get('materialIds')}']")
    assert mat.find("CustomParameter[@name='lightControl']").get("value") == "0"
    rgb = list(map(float, mat.find("CustomParameter[@name='emitColor']").get("value").split()))[:3]
    assert min(rgb) > 0.8 if key in reverse else rgb[0] > 0.8 and max(rgb[1:]) < 0.1
for profile in ("low", "high"):
    spot = mapped_node(lights.find(f"realLights/{profile}/reverseLight").get("node"))
    assert spot.tag == "Light" and float(spot.get("translation").split()[2]) < -5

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
    assert int(tank.get("capacity")) == 2 * int(reference.get("capacity"))
    assert tank.get("updateMass") == "true"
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
        for suffix, kind in [("Halo", "0"), ("Beam", "3")]:
            key = prefix + suffix + side
            assert mapped_node(key) in groups[group]
            assert lights.find(f"defaultLights/defaultLight[@node='{key}']").get("lightTypes") == kind
    for profile, suffix in [("low", "Basic"), ("high", "Full")]:
        key = prefix + "Road" + suffix
        assert mapped_node(key) in groups[group] and mapped_node(key).tag == "Light"
        assert lights.find(f"realLights/{profile}/light[@node='{key}']").get("lightTypes") == "3"

# Roof lighting stays independent of the front guard and uses high beam only.
roof = {n.get("name"): n for n in mapped_node("roofLighting")}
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
        assert lights.find(f"defaultLights/defaultLight[@node='{name}']").get("lightTypes") == "3"
    for profile, suffix in [("low", "Basic"), ("high", "Full")]:
        name = key + "Road" + suffix
        assert mapped_node(name) in group.findall("Light")
        assert lights.find(f"realLights/{profile}/light[@node='{name}']").get("lightTypes") == "3"
assert slots[mapped_node("roofHeavyDutyAccent").get("materialIds")] == accent

# The visor and brackets toggle together, independently of all roof light kits.
visor = mapped_node("dailySunVisor")
assert visor in scene[0] and visor.get("visibility") == "false"
assert mapped_node("visorHardware") in visor and mapped_node("visorAcrylic") in visor
visor_options = vehicle.findall("design4Configurations/design4Configuration")
assert [o.get("saveId") for o in visor_options] == ["none", "smoked"]
assert visor_options[0].get("isDefault") == "true"
for option, active in zip(visor_options, ["false", "true"]):
    assert [(c.get("node"), c.get("visibilityActive")) for c in option.findall("objectChange")] == [
        ("dailySunVisor", active)
    ]

# FS loads the selected front pair plus the common rear pair. Only one
# housing and its two emitters should remain visible after each shop change.
options = lights.findall("beaconLightConfigurations/beaconLightConfiguration")
assert [(o.get("saveId"), o.get("price")) for o in options] == [
    ("classic", "0"), ("standard", "500"), ("professional", "1250")]
assert [o.get("saveId") for o in options if o.get("isDefault") == "true"] == ["standard"]
assert len(lights.findall("beaconLights/beaconLight")) == 2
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
    for side in ("Left", "Right"):
        rear = lights.find(f"beaconLights/beaconLight[@realLight='dailyFlashRear{side}']/staticLight")
        beacon = opt.find(f"beaconLight[@realLight='dailyFlashBar{side}']")
        lamp, front = beacon.findall("staticLight")
        assert lamp.get("node") == prefix + side
        assert rear.get("node") == "roofBeaconRear" + side
        assert front.get("node") == "guardFlashLens" + side
        assert mapped_node(front.get("node")) in groups["guardStrobes"]
        for element in (lamp, front, rear):
            assert element.get("multiBlink") == "true"
            assert element.get("multiBlinkParameters") == rear.get("multiBlinkParameters")
            mid = mapped_node(element.get("node")).get("materialIds")
            assert model.find(f"Materials/Material[@materialId='{mid}']").get("customShaderVariation") == "staticLight"

"""Verify the Daily's store preview and figures against the FS25 vehicle configuration."""
import math
from pathlib import Path
import xml.etree.ElementTree as ET

root = Path(__file__).resolve().parents[1]
desc = ET.parse(root / "modDesc.xml")
vehicle = ET.parse(root / "objects/ivecoDaily/daily.xml")
assert vehicle.findtext("storeData/year") == "2024"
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

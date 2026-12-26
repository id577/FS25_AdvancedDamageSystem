"""Loose battery posts must line up with the charger and tester on every grade."""

from pathlib import Path
import xml.etree.ElementTree as ET


BATTERY = Path(__file__).resolve().parents[1] / "objects" / "battery"
pack = ET.parse(BATTERY / "battery_pack.i3d")
files = {f.get("fileId"): BATTERY / f.get("filename") for f in pack.findall("Files/File")}

for grade in "SML":
    pair = pack.find(f".//TransformGroup[@name='single_{grade}']/TransformGroup[@name='chargerClamps']")
    positions = []
    for name in ("clampPos", "clampNeg"):
        ref = pair.find(f"ReferenceNode[@name='{name}']")
        # GIANTS can use the scene root's name for the first instance and
        # the reference name for copies. getBatteryTerminalNode needs both.
        root = ET.parse(files[ref.get("referenceId")]).find("Scene")[0]
        assert root.get("name") == name, (grade, name, root.get("name"))
        assert root.find(".//TransformGroup[@name='cableEnd']") is not None, (grade, name)
        positions.append(tuple(map(float, ref.get("translation").split())))
    (x, y, z), negative = positions
    assert x > 0 and negative == (-x, y, z), (grade, positions)

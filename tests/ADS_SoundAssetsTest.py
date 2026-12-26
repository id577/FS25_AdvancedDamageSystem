"""Check local sound paths, including animations that bypass the ADS audio registry."""

from pathlib import Path
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
SOUNDS = ROOT / "sounds"

# Compare actual names as strings so Windows also catches case mismatches in the ZIP.
assets = set()
for path in SOUNDS.rglob("*.ogg"):
    assert len(path.relative_to(SOUNDS).parts) == 2, f"Expected one sound folder: {path}"
    assets.add(path.relative_to(ROOT).as_posix())

catalog = ET.parse(SOUNDS / "ads_sounds.xml").getroot()
references = {node.attrib["file"] for node in catalog}
for xml in (ROOT / "objects").rglob("*.xml"):
    for node in ET.parse(xml).iter("sound"):
        filename = node.get("file", "")
        if filename.lower().endswith(".ogg"):
            references.add(filename)

local = {name for name in references if not name.startswith("$data/")}
assert not local - assets, f"Missing sound files: {sorted(local - assets)}"
assert not assets - local, f"Unreferenced sound files: {sorted(assets - local)}"

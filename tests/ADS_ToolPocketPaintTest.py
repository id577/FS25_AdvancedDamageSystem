"""Case tool pockets: each paint path in ADS_ToolCase TOOL_VISUALS is the hand
model's i3d mapping of that painted mesh, so a pocket copy takes the stored
tool's own color (the 620 tester, every tool in the small service cart's drawer)."""
from pathlib import Path
import re
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
case_lua = (ROOT / "scripts/items/ADS_ToolCase.lua").read_text(encoding="utf-8")
canisters_lua = (ROOT / "scripts/items/ADS_Canisters.lua").read_text(encoding="utf-8")
block = case_lua[case_lua.index("local TOOL_VISUALS = {"):case_lua.index("M.TOOL_VISUALS = TOOL_VISUALS")]
entries = re.findall(r'\{i3d = "([^"]+)", node = "\w+"[^}]*?paint = \{(.*?)\}\}', block, re.S)
assert len(entries) == 4, entries
for i3d, paint in entries:
    hand_xml = ROOT / i3d.replace(".i3d", ".xml")
    if not hand_xml.is_file():
        hand_xml = ROOT / i3d.replace(".i3d", "Hand.xml")
    mappings = {m.get("id"): m.get("node") for m in ET.parse(hand_xml).getroot().iter("i3dMapping")}
    for name, path in re.findall(r"(\w+) = \{([\d, ]+)\}", paint):
        expected = mappings[name].split(">", 1)[1].replace("|", ", ")
        assert path == expected, (i3d, name, path, expected)
    # The paint names are the ones the tool item copies (ADS_Canisters TOOL_ITEMS paintNodes).
    names = set(re.findall(r"(\w+) = \{", paint))
    assert any(set(re.findall(r'"(\w+)"', m)) == names
               for m in re.findall(r"paintNodes = \{([^}]*)\}", canisters_lua)), (i3d, names)
print("tool pocket paint paths ok")

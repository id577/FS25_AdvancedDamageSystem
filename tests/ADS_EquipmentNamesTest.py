"""Shop names of ADS equipment: "ADS <model> <plain name>" with one model in every language.

Savegames refer to equipment by its XML path, so these paths must stay registered."""

from pathlib import Path
import re
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
EQUIPMENT = {
    "airCompressor/airCompressor.xml": "AC-100",
    "airGun/airGunItem.xml": "BG-10",
    "batteryTester/batteryTesterItem.xml": "BT-24",
    "dieselCan20/dieselCan20.xml": "FC20",
    "dieselGenerator/dieselGenerator.xml": "DG7500",
    "drainPan/drainPan.xml": "DP-18",
    "drumPump/drumPumpItem.xml": "LP-200",
    "drumTrolley/drumTrolley.xml": "DT-200",
    "drumTrolley/drumTrolley_placeable.xml": "DT-200",
    "farmJack/farmJack.xml": "FS-30",
    "fieldServiceSkid/fieldServiceSkid.xml": "SU-400",
    "greaseGun/greaseGunItem.xml": "LG-400",
    "jumperCables/jumperCablesItem.xml": "JC-350",
    "mobileCharger/mobileCharger.xml": "MC-60",
    "mobileCharger/mobileCharger_placeable.xml": "MC-60",
    "oilDispenser/oilDispenser.xml": "FD-200",
    "oilDispenser/oilDispenser_placeable.xml": "FD-200",
    "oilDrainCart/oilDrainCart.xml": "OD-65",
    "roomHeaters/m03.xml": "M03",
    "roomHeaters/m03_placeable.xml": "M03",
    "roomHeaters/m15.xml": "M15",
    "roomHeaters/m15_placeable.xml": "M15",
    "roomHeaters/m60.xml": "M60",
    "roomHeaters/m60_placeable.xml": "M60",
    "roomHeaters/w03.xml": "W03",
    "roomHeaters/w03_delivery.xml": "W03",
    "roomHeaters/w15.xml": "W15",
    "roomHeaters/w15_delivery.xml": "W15",
    "roomHeaters/w60.xml": "W60",
    "roomHeaters/w60_delivery.xml": "W60",
    "serviceCart/serviceCart.xml": "SC-341",
    "toolBox/filterPliersItem.xml": "FP-120",
    "toolBox/impactWrenchItem.xml": "IW-18",
    "toolBox/ratchetItem.xml": "RT-12",
    "toolBox/toolBox.xml": "FS-620",
    "toolBox/toolBoxSet.xml": "FS-620",
    "tractorJack/tractorJack.xml": "AJ-10 HC",
    "triWallPallet/triWallPallet.xml": "FS-120",
}

registered = {item.get("xmlFilename") for item in ET.parse(ROOT / "modDesc.xml").iterfind("storeItems/storeItem")}
languages = {path.stem: {text.get("name"): text.get("text") for text in ET.parse(path).iter("text")}
             for path in sorted((ROOT / "translations").glob("l10n_*.xml"))}
assert len(languages) == 16, sorted(languages)

for filename, model in EQUIPMENT.items():
    assert "objects/" + filename in registered, filename
    root = ET.parse(ROOT / "objects" / filename).getroot()
    key = re.fullmatch(r"\$l10n_(ads_\w+)", root.findtext("storeData/name").strip()).group(1)
    for language, texts in languages.items():
        name = texts[key]
        assert name.startswith(f"ADS {model} ") and len(name) > len(f"ADS {model} "), (language, filename, name)
        # Prompts use the plain name: the shop name without "ADS <model>".
        plain_key = {"ads_ratchet_store_name": "ads_tool_case_ratchet",
                     "ads_filter_pliers_store_name": "ads_tool_case_filter_pliers"}.get(
                         key, key.replace("_store_name", "_name"))
        if plain_key != key:
            assert name.casefold() == f"ADS {model} {texts[plain_key]}".casefold(), (language, filename, name)

print("Equipment names passed: one model per item in 16 languages, XML paths registered")

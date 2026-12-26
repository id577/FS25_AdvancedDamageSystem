"""Only the mobile stations are listed among the vehicles; other ADS equipment does not wear."""
from pathlib import Path
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
LISTED = {
    "objects/ivecoDaily/daily.xml",
    "objects/superDutyWorkshop/superDutyWorkshop.xml",
    "objects/fieldServiceSkid/fieldServiceSkid.xml",
}
# Native types that never reach the list and have no Wearable specialization.
HIDDEN_TYPES = {"pallet", "multipleItemPurchase"}
# ADS_FieldServiceSkid restores the base rule that Pallet overrides.
RESTORED_TYPES = {"adsFieldServiceSkid"}

desc = ET.parse(ROOT / "modDesc.xml")
parents = {entry.get("name"): entry.get("parent")
           for entry in desc.findall("vehicleTypes/type")}

listed, checked = set(), 0
for item in desc.findall("storeItems/storeItem"):
    filename = item.get("xmlFilename")
    vehicle = ET.parse(ROOT / filename).getroot()
    if vehicle.tag != "vehicle":
        continue
    checked += 1
    type_name = vehicle.get("type")
    native_type = type_name
    while native_type in parents:
        native_type = parents[native_type]
    # The game reads this flag from <base> and defaults to true.
    assert vehicle.find("storeData/showInVehicleMenu") is None, filename
    flag = vehicle.findtext("base/showInVehicleMenu", "true").strip()
    if flag == "true" and (native_type not in HIDDEN_TYPES or type_name in RESTORED_TYPES):
        listed.add(filename)
    if filename not in LISTED and native_type not in HIDDEN_TYPES:
        wearable = vehicle.find("wearable")
        assert wearable is not None and float(wearable.get("wearDuration", "600")) == 0, (
            filename + " must not wear")

assert listed == LISTED, sorted(listed ^ LISTED)
print(f"ADS_VehicleListTest: PASS ({checked} vehicle items checked)")

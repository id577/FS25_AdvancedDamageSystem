from pathlib import Path
import subprocess
import sys
import tempfile
import xml.etree.ElementTree as ET


ROOT = Path(__file__).resolve().parents[1]
IMPORT = ROOT / "tools" / "import_service_points.py"
MODEL = "basegame:data/vehicles/example.xml"
FILTER = "filter/oilFilter/marker"
OUTLET = "drain/motorOil/outlet"


def write_export(path, entries):
    root = ET.Element("servicePoints", version="1")
    for variant, points in entries:
        model = ET.SubElement(root, "model", key=MODEL, variant=variant)
        for point_id, x in points:
            ET.SubElement(model, "point", id=point_id, anchor="root", x=str(x), y="0", z="0")
    ET.ElementTree(root).write(path, encoding="utf-8", xml_declaration=True)


def run_import(export, catalog, *options, succeeds=True):
    result = subprocess.run(
        [sys.executable, str(IMPORT), str(export), "--catalog", str(catalog), *options],
        capture_output=True,
        text=True,
    )
    assert (result.returncode == 0) == succeeds, result.stdout + result.stderr
    return result.stdout + result.stderr


with tempfile.TemporaryDirectory() as directory:
    directory = Path(directory)
    export = directory / "servicePointsExport.xml"
    catalog = directory / "servicePoints.xml"
    catalog.write_bytes(b'<servicePoints version="1" />')
    old_catalog = catalog.read_bytes()

    write_export(export, [("motor=1", [(FILTER, "1.25")])])
    assert "1 new, 0 unchanged, 0 conflicting" in run_import(export, catalog)
    assert catalog.read_bytes() == old_catalog
    run_import(export, catalog, "--apply")
    first_catalog = catalog.read_bytes()
    assert ET.parse(catalog).find(".//point").attrib["x"] == "1.25"
    assert "0 new, 1 unchanged, 0 conflicting" in run_import(export, catalog, "--apply")
    assert catalog.read_bytes() == first_catalog

    write_export(export, [("motor=1", [(FILTER, "2"), (OUTLET, "3")])])
    review = run_import(export, catalog, "--apply", succeeds=False)
    assert "1 new, 0 unchanged, 1 conflicting" in review
    assert "Published root (1.25, 0.0, 0.0)" in review
    assert catalog.read_bytes() == first_catalog
    run_import(export, catalog, "--apply", "--replace-conflicts")
    entry = ET.parse(catalog).find(".//model[@variant='motor=1']")
    assert entry.find(f"point[@id='{FILTER}']").get("x") == "2.0"
    assert entry.find(f"point[@id='{OUTLET}']").get("x") == "3.0"
    second_catalog = catalog.read_bytes()

    write_export(export, [("motor=1", [(FILTER, "1")]), ("motor=2", [(FILTER, "2")])])
    assert "Configurations disagree" in run_import(export, catalog, "--apply", "--model-wide", MODEL, succeeds=False)
    assert catalog.read_bytes() == second_catalog
    write_export(export, [("motor=1", [(FILTER, "4")]), ("motor=2", [(FILTER, "4")])])
    run_import(export, catalog, "--apply", "--model-wide", MODEL)
    entry = ET.parse(catalog).find(".//model[@variant='*']")
    assert entry.find(f"point[@id='{FILTER}']").get("x") == "4.0"
    promoted_catalog = catalog.read_bytes()

    write_export(export, [("motor=2", [(FILTER, "4")])])
    assert "0 new, 1 unchanged, 0 conflicting" in run_import(export, catalog, "--apply")
    assert catalog.read_bytes() == promoted_catalog
    write_export(export, [("motor=2", [(FILTER, "9")])])
    assert "Model-wide root (4.0, 0.0, 0.0)" in run_import(export, catalog, "--apply", succeeds=False)
    assert catalog.read_bytes() == promoted_catalog

    for points in ([(FILTER, "NaN")], [(FILTER, "1"), (FILTER, "2")], [("filter/oilFilter/missingRole", "1")],
                   [("electrical/unknown/socket", "1")], [("electrical/blockHeater/marker", "1")],
                   [("blowOut/radiator/0", "1")], [("blowOut/airIntake/01", "1")]):
        write_export(export, [("motor=1", points)])
        run_import(export, catalog, "--apply", "--replace-conflicts", succeeds=False)
        assert catalog.read_bytes() == promoted_catalog

    ids = {
        "manual/inspection/marker", "manual/battery/marker", "grease/chassisLubrication/check",
        "grease/chassisLubrication/marker", "grease/implementJointLubrication/marker",
        "fasteners/implementFasteners/marker", "fuel/diesel/fill", "air/supply/marker", "electrical/blockHeater/socket",
        "blowOut/radiator/1", "blowOut/radiator/2", "blowOut/airIntake/1", "finding/alternator/marker",
    }
    write_export(export, [("motor=3", [(point_id, "0.5") for point_id in sorted(ids)])])
    document = ET.parse(export)
    document.find(".//point[@id='air/supply/marker']").set("anchor", "root/external")
    document.write(export)
    run_import(export, catalog, "--apply")
    entry = ET.parse(catalog).find(".//model[@variant='motor=3']")
    assert entry.find("point[@id='air/supply/marker']").get("anchor") == "root/external"
    assert {point.get("id") for point in entry} == ids

    # A numeric saveId is distinct from an old index. Some configuration
    # types have no unique ID, so a published scope can contain both.
    stable = "design=1;motor=@2;wheel=@semi%3B%3D%25%20%26"
    write_export(export, [(stable, [(OUTLET, "5")])])
    run_import(export, catalog, "--apply")
    assert ET.parse(catalog).find(f".//model[@variant='{stable}']/point").get("x") == "5.0"
    assert "0 new, 1 unchanged, 0 conflicting" in run_import(export, catalog)
    for invalid in ("wheel=@", "wheel=@foo%2", "wheel=@foo%zz", "wheel=@foo=2",
                    "wheel=@foo;wheel=1", "wheel=@foo;motor=@bar", "wheel=0"):
        write_export(export, [(invalid, [(OUTLET, "5")])])
        run_import(export, catalog, succeeds=False)

"""Review or publish a Point Editor export to the ADS service point catalog."""

import argparse
from dataclasses import dataclass
import math
import os
from pathlib import Path
import re
import tempfile
import xml.etree.ElementTree as ET


VERSION = "1"
CATALOG = Path(__file__).resolve().parents[1] / "xml" / "servicePoints.xml"
POINT_ROLES = {
    "fluid": {"check", "fill", "opening"},
    "drain": {"outlet", "marker", "reach", "plug"},
    "filter": {"marker", "reach", "body"},
    "zone": {"marker"},
    "manual": {"marker"},
    "grease": {"check", "marker"},
    "fasteners": {"marker"},
    "fuel": {"fill"},
    "air": {"marker"},
    "finding": {"marker"},
}
# Positive legacy indices or a tagged FS25 saveId escaped by ADS_Utils.encodeDelimitedString.
SELECTOR = re.compile(r"[A-Za-z0-9_.-]+=(?:[1-9][0-9]*|@(?:[A-Za-z0-9_.~-]|%[0-9A-F]{2})+)")
MODEL = re.compile(r"[^:\\/\s]+:[^:\\\x00-\x1f]+\.xml")
POINT_ID = re.compile(r"([^/\s]+)/([^/\s]+)/([^/\s]+)")


@dataclass(frozen=True)
class Point:
    anchor: str
    xyz: tuple[float, float, float]


def describe_scope(model, variant):
    return f"{model} [{variant or 'no selectors'}]"


def validate_scope(model, variant, allow_model_wide):
    if not MODEL.fullmatch(model):
        raise ValueError(f"Invalid vehicle XML key {model!r}")
    path = model.split(":", 1)[1]
    if any(part in {"", ".", ".."} for part in path.split("/")):
        raise ValueError(f"Invalid vehicle XML path in {model!r}")
    if variant == "*" and allow_model_wide:
        return
    selectors = variant.split(";") if variant else []
    if not all(SELECTOR.fullmatch(selector) for selector in selectors):
        raise ValueError(f"Invalid configuration for {describe_scope(model, variant)}")
    names = [selector.split("=", 1)[0] for selector in selectors]
    if names != sorted(set(names)):
        raise ValueError(f"Duplicate or unsorted configuration in {describe_scope(model, variant)}")


def read_point(node):
    if node.tag != "point" or node.attrib.keys() != {"id", "anchor", "x", "y", "z"} or len(node):
        raise ValueError("Invalid point element")
    point_id = node.attrib["id"]
    match = POINT_ID.fullmatch(point_id)
    if not match:
        raise ValueError(f"Invalid point ID {point_id!r}")
    family, key, role = match.groups()
    if family == "electrical":
        supported = key == "blockHeater" and role == "socket"
    elif family == "blowOut":
        supported = key in {"radiator", "airIntake"} and re.fullmatch(r"[1-9][0-9]*", role)
    else:
        supported = role in POINT_ROLES.get(family, ())
    if not supported:
        raise ValueError(f"Unsupported point ID {point_id!r}")
    anchor = node.attrib["anchor"]
    if anchor not in {"root", "root/external"} and not re.fullmatch(r"component/[1-9][0-9]*/[^\r\n\t]+", anchor):
        raise ValueError(f"Invalid anchor for {point_id}")
    xyz = tuple(float(node.attrib[axis]) for axis in "xyz")
    if not all(math.isfinite(value) for value in xyz):
        raise ValueError(f"Invalid coordinates for {point_id}")
    return point_id, Point(anchor, xyz)


def read_document(content, *, allow_model_wide=False):
    root = ET.fromstring(content)
    if root.tag != "servicePoints" or root.attrib != {"version": VERSION}:
        raise ValueError(f"Expected servicePoints XML version {VERSION}")
    data = {}
    for model_node in root:
        if model_node.tag != "model" or model_node.attrib.keys() - {"key", "variant"}:
            raise ValueError("Invalid model element")
        model = model_node.get("key", "")
        variant = model_node.get("variant", "")
        validate_scope(model, variant, allow_model_wide)
        scope = (model, variant)
        if scope in data:
            raise ValueError(f"Duplicate model entry for {describe_scope(*scope)}")
        points = {}
        for node in model_node:
            point_id, point = read_point(node)
            if point_id in points:
                raise ValueError(f"Duplicate {point_id} for {describe_scope(*scope)}")
            points[point_id] = point
        data[scope] = points
    return data


def promote_models(data, models):
    missing = models - {model for model, _ in data}
    if missing:
        raise ValueError(f"Model key missing from export: {', '.join(sorted(missing))}")
    promoted = {}
    for (model, variant), points in data.items():
        scope = (model, "*" if model in models else variant)
        target = promoted.setdefault(scope, {})
        for point_id, point in points.items():
            if point_id in target and target[point_id] != point:
                raise ValueError(f"Configurations disagree on {point_id} for {model}")
            target[point_id] = point
    return promoted


def write_document(path, data, original):
    root = ET.Element("servicePoints", version=VERSION)
    for (model, variant), points in sorted(data.items()):
        model_node = ET.SubElement(root, "model", key=model, variant=variant)
        for point_id, point in sorted(points.items()):
            x, y, z = (repr(value) for value in point.xyz)
            ET.SubElement(model_node, "point", id=point_id, anchor=point.anchor, x=x, y=y, z=z)
    ET.indent(root, space="    ")
    with tempfile.NamedTemporaryFile(dir=path.parent, prefix=".servicePoints-", suffix=".tmp", delete=False) as file:
        temporary = Path(file.name)
    try:
        with temporary.open("wb") as file:
            ET.ElementTree(root).write(file, encoding="utf-8", xml_declaration=True)
            file.write(b"\n")
        if path.read_bytes() != original:
            raise ValueError("Catalog changed during import. Review the export again.")
        os.replace(temporary, path)
    finally:
        temporary.unlink(missing_ok=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("export", type=Path, help="XML exported by the Point Editor")
    parser.add_argument("--catalog", type=Path, default=CATALOG, help="Published XML to update (default: xml/servicePoints.xml)")
    parser.add_argument("--apply", action="store_true", help="Write the reviewed changes")
    parser.add_argument("--replace-conflicts", action="store_true", help="Approve replacement of conflicting catalog entries")
    parser.add_argument("--model-wide", action="append", default=[], metavar="MODEL_KEY",
                        help="Publish the named model's points for all configurations. Can be repeated.")
    args = parser.parse_args()
    try:
        if args.catalog.resolve() == args.export.resolve():
            raise ValueError("Select separate export and catalog files")
        additions = promote_models(read_document(args.export.read_bytes()), set(args.model_wide))
        original = args.catalog.read_bytes()
        catalog = read_document(original, allow_model_wide=True)
        updates = {}
        added = unchanged = conflicts = 0
        for scope, points in sorted(additions.items()):
            for point_id, point in sorted(points.items()):
                published = catalog.get(scope, {}).get(point_id)
                inherited = published is None and scope[1] != "*"
                if inherited:
                    published = catalog.get((scope[0], "*"), {}).get(point_id)
                location = f"{describe_scope(*scope)} | {point_id}"
                if published == point:
                    unchanged += 1
                    continue
                updates.setdefault(scope, {})[point_id] = point
                if published is None:
                    added += 1
                    print(f"ADD {location} {point.anchor} {point.xyz}")
                else:
                    conflicts += 1
                    print(f"CONFLICT {location}")
                    source = "Model-wide" if inherited else "Published"
                    print(f"  {source} {published.anchor} {published.xyz}")
                    print(f"  Export    {point.anchor} {point.xyz}")
        print(f"{added} new, {unchanged} unchanged, {conflicts} conflicting")
        if not args.apply:
            print("Preview only. Use --apply to publish.")
            return 0
        if conflicts and not args.replace_conflicts:
            raise ValueError("Review the conflicts and use --replace-conflicts to approve replacement")
        if updates:
            for scope, points in updates.items():
                catalog.setdefault(scope, {}).update(points)
            write_document(args.catalog, catalog, original)
            print(f"Updated {args.catalog}")
        return 0
    except (OSError, ValueError, ET.ParseError) as error:
        parser.exit(1, f"Import failed. {error}\n")


if __name__ == "__main__":
    raise SystemExit(main())

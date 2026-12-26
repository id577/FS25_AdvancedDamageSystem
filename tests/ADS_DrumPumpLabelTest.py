"""LP-200 artwork and single-layer print surfaces.

Run on the installed model with the local ADS mesh reader, or pass the inline
I3D export before conversion. A checkout without the reader still checks the
runtime atlas and its assignments.
"""

from pathlib import Path
import sys
import xml.etree.ElementTree as ET

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
MODEL = ROOT / "objects/drumPump/drumPump.i3d"


def check_artwork():
    scene = ET.parse(MODEL)
    files = {f.get("fileId"): f.get("filename") for f in scene.find("Files")}
    for name in ("pumpBody", "leverVisual"):
        slots = scene.find(f".//Shape[@name='{name}']").get("materialIds").split(",")
        atlas = scene.find(f"Materials/Material[@materialId='{slots[0]}']/Texture")
        assert files[atlas.get("fileId")] == "drumPump_diffuse.dds", name
    with Image.open(MODEL.with_name("drumPump_diffuse.dds")) as image:
        # Printed area of the atlas, excluding the solid material swatches.
        label = image.crop((50, 38, 462, 474))
        assert label.getchannel("A").getextrema()[0] >= 250, "Transparent nameplate"
        low, high = label.getchannel("R").getextrema()
        assert high - low > 150, "Missing LP-200 graphics"


def triangles(path):
    if path.suffix == ".shapes":
        sys.path.insert(0, str(ROOT / "1_other_data/drumTrolley"))
        from shapes_info import shapes

        return {name: mesh["pos"][mesh["idx"]] for name, mesh in shapes(path).items()}

    result = {}
    for shape in ET.parse(path).findall("Shapes/IndexedTriangleSet"):
        points = np.array([v.get("p").split() for v in shape.find("Vertices")], dtype=float)
        indices = np.array([t.get("vi").split() for t in shape.find("Triangles")], dtype=int)
        result[shape.get("name")] = points[indices]
    assert result, "Pass the inline I3D before conversion or its .shapes file"
    return result


def check_print(name, mesh, center, right, up, width, height):
    """Probe the print in local millimetres. Adjacent faces may share edges."""
    basis = np.column_stack((right, up, np.cross(right, up)))
    local = (mesh * 1000 - center) @ basis
    normal = np.cross(local[:, 1] - local[:, 0], local[:, 2] - local[:, 0])
    # Ignore the bevels, rivets and parts deeper inside the housing.
    parallel = normal[:, 2] > 0.999 * np.linalg.norm(normal, axis=1)
    faces = local[parallel & (np.abs(local[:, :, 2]).max(axis=1) < 1.2)]
    # Offset the probes from the panel diagonals and omit the riveted corners.
    for u in (-0.39, -0.21, 0.017, 0.18, 0.37):
        for v in (-0.35, -0.13, 0.07, 0.32):
            a = faces[:, :, :2] - (u * width, v * height)
            b = np.roll(a, -1, axis=1)
            sides = a[:, :, 0] * b[:, :, 1] - a[:, :, 1] * b[:, :, 0]
            hits = faces[(sides >= 0).all(axis=1)]
            assert len(hits) == 1, f"{name} at {u}, {v}: expected one front face, got {len(hits)}"


def check_geometry(meshes):
    right = np.array([1, 0, 1]) / np.sqrt(2)
    up = np.array([0, 1, 0])
    center = 35.03 * np.cross(right, up) + 104 * up
    check_print("body plate", meshes["pumpBody"], center, right, up, 39, 76)

    along = np.array([-6, -1, 0]) / np.sqrt(37)
    up = np.array([-1, 6, 0]) / np.sqrt(37)
    for side in (-1, 1):
        center = [-98, 15, side * 8.8] + 57 * along
        check_print(f"lever {side}", meshes["leverVisual"], center, -side * along, up, 63, 14.4)


if __name__ == "__main__":
    check_artwork()
    if len(sys.argv) > 1:
        check_geometry(triangles(Path(sys.argv[1])))
    elif (ROOT / "1_other_data/drumTrolley/shapes_info.py").is_file():
        check_geometry(triangles(MODEL.with_suffix(".i3d.shapes")))
    else:
        print("Atlas checked. For geometry, pass the inline drumPump.i3d export.")

"""Check decoded world-marker coverage, including the small DDS levels used on screen."""
from io import BytesIO
from pathlib import Path
from struct import pack_into, unpack_from

import numpy as np
from PIL import Image


UI = Path(__file__).resolve().parents[1] / "images/textures/ui"


def levels(name, columns, rows, cell=256):
    data = (UI / f"servicePoint{name}.dds").read_bytes()
    assert data[:4] == b"DDS " and data[84:88] == b"DXT5", name
    assert data[32:36] == bytes.fromhex("d9e88a28") and data[40] == 8, name
    height, width = unpack_from("<II", data, 12)
    assert (width, height) == (columns * cell, rows * cell), name
    count = unpack_from("<I", data, 28)[0]
    assert count >= (2 if cell == 256 else 1), name
    offset = 128
    for level in range(count):
        header = bytearray(data[:128])
        pack_into("<III", header, 12, height, width, width * height)
        pack_into("<I", header, 28, 1)
        end = offset + width * height
        with Image.open(BytesIO(header + data[offset:end])) as image:
            alpha = np.asarray(image.getchannel("A"), dtype=float) / 255
        tiles = alpha.reshape(rows, cell, columns, cell).transpose(0, 2, 1, 3).reshape(-1, cell, cell)
        assert not tiles[:, [0, -1], :].any() and not tiles[:, :, [0, -1]].any(), (name, level)
        yield tiles
        offset, height, width, cell = end, height // 2, width // 2, cell // 2
    assert offset == len(data), name


def check_rim(tile, radius, thickness):
    # Measure opacity in the same design coordinates at every level. A blur
    # that merely fattens the ring or closes the vehicle's gap should fail.
    n = len(tile)
    y, x = (np.mgrid[:n, :n] + 0.5) * 256 / n - 128
    r = np.hypot(x, y)
    expected = 2 * np.pi * radius * thickness
    assert abs(tile.sum() * (256 / n) ** 2 / expected - 1) < 0.025
    assert abs(np.average(r, weights=tile) - radius) < 0.4
    # Each angular slice should cover roughly the same area, including diagonals.
    angle = np.arctan2(y, x)
    coverage = np.histogram(angle, bins=32, range=(-np.pi, np.pi), weights=tile)[0]
    assert np.max(abs(coverage / coverage.mean() - 1)) < 0.11
    assert np.max(abs(np.diff(tile, axis=1))) < 0.88, "hard alpha steps alias at marker size"


for face, condition, _, _ in levels("Marker", 2, 2):
    assert face[len(face) // 2, len(face) // 2] == 1
    check_rim(condition, 109.55, 14.96)
for quiet, missing, focus, shadow in levels("Focus", 2, 2):
    check_rim(quiet, 116, 7)
    assert 0.60 < missing.sum() / quiet.sum() < 0.74
    assert focus.any() and not focus[len(focus) // 2:].any() and shadow.any()
for inner, outer in levels("Vehicle", 2, 1):
    check_rim(inner, 97.3, 3.72)
    check_rim(outer, 112, 5.22)
    assert not np.minimum(inner, outer).any()
for (pulse,) in levels("Ring", 1, 1):
    check_rim(pulse, 113.5, 6.98)
for tiles in levels("Progress", 16, 8, 128):
    # 120 clockwise steps, then the track and moving tip. Preserve empty cells.
    assert np.all(np.diff(tiles[:120].sum(axis=(1, 2))) > 0)
    assert tiles[120].sum() > tiles[119].sum() and tiles[121, 64, 64] == 1
    assert not tiles[122:].any()

"""Verify the DDS masks against the stored texels of the carton atlas.

The GIANTS converter can flip a PNG when writing bottom-left DDS data.
Matching dimensions alone does not catch a mask whose empty atlas region
then overlaps a rendered face. Run: python tests/ADS_BoxTextureAlignmentTest.py
"""

from pathlib import Path

import numpy as np
from PIL import Image


ROOT = Path(__file__).resolve().parents[1]
TEXTURES = ROOT / "images/textures/airFilterBox"


def verify_mask(diffuse_name, mask_name):
    diffuse = np.asarray(Image.open(TEXTURES / diffuse_name).convert("RGBA"))
    mask = np.asarray(Image.open(TEXTURES / mask_name).convert("RGBA"))
    assert diffuse.shape == mask.shape, f"Mask size disagrees with {diffuse_name}"
    assert mask[:, :, 0].max() <= 3, "Scratch channel must remain disabled"
    assert mask[:, :, 1].min() >= 252, "Dirt mask must not add baked occlusion"

    # Exclude unused black areas and transparent paper margins.
    surface = (diffuse[:, :, :3].max(axis=2) > 10) & (diffuse[:, :, 3] > 127)
    assert surface.any(), "The diffuse atlas must contain a visible surface"
    missing = np.count_nonzero(surface & (mask[:, :, 2] < 5)) / np.count_nonzero(surface)
    assert missing < 0.01, (
        f"{mask_name}: {missing:.1%} of the surface has no dirt mask; "
        "check stored DDS orientation against the diffuse atlas"
    )
    print(f"{mask_name}: surface coverage {1 - missing:.3%}")
    return mask[:, :, 2]


wear = verify_mask("airFilterBox_diffuse.dds", "airFilterBox_vmask.dds")
# The padded kraft atlas has full coverage even if the mask is flipped.
# Check the fronts and ends of both cartons in top-left DDS coordinates.
for x, y, width, height in (
    (12, 328, 688, 228), (724, 12, 288, 228),    # Air filter
    (500, 580, 512, 396), (724, 264, 288, 292),  # Spare parts
):
    face = wear[y:y + height, x:x + width]
    center = face[height // 3:2 * height // 3, width // 4:-width // 4].mean()
    assert face[-12:].mean() > center + 50, f"Missing wear at the base of face ({x}, {y})"
    assert face[:, :12].mean() > center + 25, f"Missing edge wear on face ({x}, {y})"

verify_mask("airFilterBox_label_S_original.dds", "airFilterBox_label_vmask.dds")


def tape_edges(strip):
    # The silver tape has similar red and blue levels, unlike the kraft paper.
    rgb = strip.mean(axis=0)
    tape = rgb[:, 0] - rgb[:, 2] < 12
    edges = np.flatnonzero(np.diff(tape)) / len(tape)
    assert len(edges) == 4 and not tape[0], "Expected two separate strips across the fold"
    return edges


resealed = np.asarray(Image.open(TEXTURES / "airFilterBox_resealed_diffuse.dds").convert("RGB"))
assert resealed.shape[:2] == wear.shape, "Both carton finishes share the same UVs"
for lid, front in (
    (resealed[12:304, 12:700], resealed[328:556, 12:700]),
    (resealed[580:880, 12:476], resealed[580:976, 500:1012]),
):
    # Opposite sides share UVs. The back meets the lid in reverse order.
    ends = tape_edges(front[6:11])
    assert np.allclose(tape_edges(lid[-10:-5]), ends, atol=0.015), "Tape misses the front fold"
    assert np.allclose(tape_edges(lid[5:10, ::-1]), ends, atol=0.015), "Tape misses the back fold"

print("ADS_BoxTextureAlignmentTest: PASS")

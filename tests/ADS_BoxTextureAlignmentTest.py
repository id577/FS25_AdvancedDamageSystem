"""Verify the DDS masks against the stored texels of the legacy box atlas.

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

    # Exclude the black, unused atlas area and transparent paper margins.
    surface = (diffuse[:, :, :3].max(axis=2) > 10) & (diffuse[:, :, 3] > 127)
    assert surface.any(), "The diffuse atlas must contain a visible surface"
    missing = np.count_nonzero(surface & (mask[:, :, 2] < 5)) / np.count_nonzero(surface)
    assert missing < 0.01, (
        f"{mask_name}: {missing:.1%} of the surface has no dirt mask; "
        "check stored DDS orientation against the diffuse atlas"
    )
    print(f"{mask_name}: surface coverage {1 - missing:.3%}")


verify_mask("airFilterBox_diffuse.dds", "airFilterBox_vmask.dds")
verify_mask("airFilterBox_label.dds", "airFilterBox_label_vmask.dds")
print("ADS_BoxTextureAlignmentTest: PASS")
